"""An offline Redivis: every network read in the package goes through
eco._http.get, which the `redivis` fixture replaces with a dict of URLs."""
import json
import urllib.error

import pytest

import eco
from eco import _config as C
from eco import _http as H
from eco import _state as S

MANIFEST = """eco_version,date,eco_redivis_version,eco_2_redivis_version,eco_meta_redivis_version,n_tables,note
1,2026-11-01T00:00:00Z,v1.0,,v1.0,2,first
2,2026-11-02T00:00:00Z,v1.1,,v2.0,2,
3,2026-11-03T00:00:00Z,v1.1,v1.0,v3.0,3,"with eco_2"
"""

CORE = {
    "a": "unit,taxon,y,occasion,unit_elev\ns1,SP1,0,1,10\ns1,SP1,1,2,10\ns2,SP1,0,1,20\n",
    "a__taxa": "taxon,scientificName\nSP1,Aus bus\n",
    "b": "unit,taxon,y,period\ni1,NA1,1,1\ni1,NA1,0,2\nNone,NA1,1,2\n",
    "b__taxa": "taxon,scientificName\nNA1,Cus dus\n",
    "c": "unit,taxon,y,period,occasion\nu,T,1,1,1\n",
    "c__taxa": "taxon,scientificName\nZ,Zus\nT,Tus\n",
    "c__periods": "period,period_year\n2,2021\n1,2020\n",
}
SHARDS = {"eco": ["a", "a__taxa", "b", "b__taxa"], "eco_2": ["c", "c__taxa", "c__periods"]}
CURRENT = {"eco": "v1.1", "eco_2": "v1.0", "eco_meta": "v3.0"}

META = {
    "metadata": (
        "table,n_rows,n_units,n_taxa,n_periods,n_occasions,max_y,response_type,unit_kind,survey_evidence,"
        "sample_floor,coordinates_coarsened,variables,script,temporal_structure,occasion_kind,multinomial_type,"
        "coordinates,taxon_inclusion,period_kind,state_kind,has_trap,has_distance_bins,is_edna,"
        "has_obs_covariates,detection_certainty,effort_column\n"
        "a,3,40,1,1,2,1,detection,site,deposited_matrix,meets,FALSE,unit|taxon|y,data/a.R,occasions,time,,"
        "as_published,single,,,FALSE,FALSE,FALSE,FALSE,FALSE,obs_effort\n"
        "b,3,2,1,2,1,1,detection,individual,inferred,below (2 units < 30),TRUE,unit|taxon|y,data/b.R,periods,"
        "none,,none,single,session,,TRUE,FALSE,FALSE,FALSE,FALSE,\n"
        "c,1,35,2,1,1,3,count,site,effort_table,meets,FALSE,unit|taxon|y,data/c.R,periods_and_occasions,"
        "method+spatial,removal,coarsened,recorded,year_or_season,,FALSE,FALSE,TRUE,TRUE,FALSE,\n"
        "zz_unreleased,1,1,1,1,1,1,count,site,inferred,meets,FALSE,unit,data/zz.R,none,none,,none,single,,,"
        "FALSE,FALSE,FALSE,FALSE,FALSE,\n"),
    "tags": (
        "table,rater,taxon_group,response_type,model_family,unit_kind,sampling_protocol,design,realm,country,notes,status\n"
        "a,x,Mammals,detection,Single-season occupancy,site,camera_trap,d,Terrestrial,USA,,tagged\n"
        "b,x,Birds,detection,CJS capture-recapture,individual,mist_net,d,Terrestrial,BRA,,tagged\n"
        "c,x,Fish,count,N-mixture,site,electrofishing,d,Freshwater,USA,,tagged\n"
        "zz_unreleased,x,Fish,count,N-mixture,site,electrofishing,d,Freshwater,USA,,tagged\n"),
    "biblio": (
        "table,title,creator,pub_date,citation,reference,doi_data,doi_paper,source_url,source_via,spdx,"
        "original_license,bibtex\n"
        'a,"Data for ""Tapirs""",A. Author,2020-01-01,"Author, A. (2020). Tapirs. https://doi.org/10.5061/DRYAD.X1",'
        '"Author, A. (2020). The paper.",https://doi.org/10.5061/DRYAD.X1,10.1111/p.1,https://datadryad.org/x1,dryad,'
        'CC0-1.0,CC0 1.0,"@misc{a,\n  title = {Tapirs data}\n}\n\n@article{a_paper,\n  title = {The paper}\n}"\n'
        "b,Birds & nets,B. Author,2021-05-05,\"Author, B. (2021). Birds.\",,doi:10.5061/dryad.x1,,"
        "https://datadryad.org/x1,dryad,CC0-1.0,CC0 1.0,\n"
        "c,Fish,C. Author,2022,\"Author, C. (2022). Fish.\",\"Author, C. (2022). Fish\",,,https://example.org/fish/,"
        "web,CC-BY-NC-4.0,CC BY-NC 4.0,\n"
        "zz_unreleased,Held,Z,2023,\"Z (2023). Held.\",,10.1/zz,,https://example.org/zz,web,CC-BY-4.0,CC BY 4.0,\n"),
    "collections": (
        "collection,label,kind,definition,rule,coverage,basis,maintainer,added\n"
        "camera_trap,Camera traps,protocol,Tables from camera traps,sampling_protocol == camera_trap,all-tables,"
        "rule,eco,2026-12-21\n"
        "site_counts,Counts at sites,design,Repeated counts at sites,response_type == count,all-tables,rule,eco,"
        "2026-12-21\n"),
    "collection_members": (
        "table,collection,basis\na,camera_trap,rule:x\nc,site_counts,rule:y\nzz_unreleased,site_counts,rule:y\n"),
}


class Fake:
    def __init__(self):
        self.calls = []
        self.bytes = {}          # table -> size reported in the listing
        self.down = set()        # dataset names that fail

    def __call__(self, url, dest):
        self.calls.append(url)
        body = self.body(url)
        with open(dest, "w", encoding="utf-8", newline="") as f:
            f.write(body)

    def body(self, url):
        if url == C.MANIFEST_URL:
            return MANIFEST
        path = url[len(C.API):].split("?")[0]
        kind, ref = path.split("/")[1:3]
        rest = path.split("/")[3:]
        parts = ref.split(".", 1)[1].split(":")      # owner.<name>:<ref>[:<tag>][.<table>]
        name = parts[0]
        if name in self.down:
            raise urllib.error.URLError("down")
        tail = parts[-1]
        table = None
        if kind == "tables":
            tail, table = tail.split(".", 1)
        tag = tail.replace("_", ".") if len(parts) == 3 else CURRENT[name]
        if kind == "datasets" and not rest:
            return json.dumps({"version": {"tag": tag}})
        if kind == "datasets":
            names = list(META) if name == "eco_meta" else SHARDS[name]
            return json.dumps({"results": [{"name": n, "numRows": 3, "numBytes": self.bytes.get(n, 10),
                                            "updatedAt": 1700000000000} for n in names]})
        return (META if name == "eco_meta" else CORE)[table]


@pytest.fixture
def redivis(monkeypatch, tmp_path):
    fake = Fake()
    monkeypatch.setattr(H, "get", fake)
    monkeypatch.setattr(C, "CORES", (C.Dataset("eco", "4j5q"), C.Dataset("eco_2", "3fnj")))
    monkeypatch.setenv("ECO_CACHE_DIR", str(tmp_path / "cache"))
    monkeypatch.delenv("ECO_CACHE", raising=False)
    S.pin = None
    S.manifest = None
    S.cite_reminded = True
    S.cache_enabled = None
    S.clear_session_cache()
    yield fake
    eco.reset_version()
    S.manifest = None
