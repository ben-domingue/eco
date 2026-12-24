"""filter(), collections and cite(), against the offline Redivis."""
import pandas as pd
import pytest

import eco
from eco._filter import licence_ok


def names(**k):
    return list(eco.filter(**k)["table"])


def test_filter_substring_and_bounds(redivis):
    assert names() == ["a", "b", "c"]
    assert names(model_family="OCCUPANCY") == ["a"]
    assert names(taxon_group=["Birds", "fish"]) == ["b", "c"]
    assert names(protocol="camera") == ["a"]
    assert names(min_units=30) == ["a", "c"]
    assert names(min_units=30, country="USA", realm="fresh") == ["c"]
    assert names(multi_species=True) == ["c"] and names(multi_species=False) == ["a", "b"]
    assert names(sample_floor=True) == ["a", "c"]
    assert names(min_units=10 ** 9) == []
    f = eco.filter(taxon_group="Mammals")
    assert f["licence"].item() == "CC0-1.0" and f["model_family"].item() == "Single-season occupancy"


def test_filter_design_attributes_are_exact(redivis):
    assert names(temporal_structure="periods") == ["b"]              # not periods_and_occasions
    assert names(occasion_kind="spatial") == ["c"]                   # a crossing matches each kind
    assert names(occasion_kind=["time", "method"]) == ["a", "c"]
    assert names(multinomial_type="removal") == ["c"]
    assert names(coordinates=["none", "coarsened"]) == ["b", "c"]
    assert names(has_trap=True) == ["b"] and names(has_trap=False) == ["a", "c"]
    assert names(is_edna=True, has_obs_covariates=True) == ["c"]
    assert names(effort_declared=True) == ["a"] and names(effort_declared=False) == ["b", "c"]
    assert names(period_kind="session") == ["b"]
    assert names(state_kind="location") == []


def test_filter_licence(redivis):
    assert names(licence="public-domain") == ["a", "b"]
    assert names(licence="permissive") == ["a", "b"]
    assert names(licence="cc-by-nc-4.0") == ["c"]
    s = pd.Series(["CC0-1.0", "CC-BY-4.0", "CC-BY-NC-4.0", "CC-BY-SA-4.0", "CC-BY-3.0-IGO", "OGL-UK-3.0",
                   "ODC-By-1.0", "ODbL-1.0", "GPL-3.0", None, "Custom"])
    assert list(licence_ok(s, "permissive")) == [True, True, False, False, True, True, True, False, False,
                                                 False, False]
    assert list(licence_ok(s, ["public-domain", "GPL-3.0"])) == [True] + [False] * 7 + [True, False, False]


def test_collections(redivis):
    c = eco.collections()
    assert c.set_index("collection")["n_tables"].to_dict() == {"camera_trap": 1, "site_counts": 1}
    assert list(eco.collections(kind="design")["collection"]) == ["site_counts"]
    assert eco.collection("site_counts", quiet=True) == ["c"]        # the unreleased member is not offered
    assert names(collection=["camera_trap", "site_counts"]) == ["a", "c"]
    assert names(collection="camera_trap", taxon_group="Fish") == []
    assert list(eco.collection_members(tables="a")["collection"]) == ["camera_trap"]
    with pytest.raises(eco.EcoError, match='Did you mean "camera_trap"'):
        eco.collection("camera_traps")
    with pytest.raises(eco.EcoError, match="no collection of kind"):
        eco.collections(kind="colour")


def test_cite_text_is_one_entry_per_deposit_and_paper(redivis):
    got = eco.cite(["a", "b"])
    # a and b share a deposit (the same DOI, written two ways); b's citation is not repeated
    assert got == ["Author, A. (2020). Tapirs. https://doi.org/10.5061/DRYAD.X1",
                   "Author, A. (2020). The paper.",
                   "Domingue, B. W. (2026). eco: a warehouse of ecological detection data (version 3). "
                   "https://ben-domingue.github.io/eco/"]
    # c's reference restates its citation, so it is not a second entry
    assert eco.cite("c", eco=False) == ["Author, C. (2022). Fish."]
    with pytest.warns(UserWarning, match="no bibliography row"):
        assert eco.cite(["nope"], eco=False) == []


def test_cite_bibtex_keys_do_not_depend_on_the_tables_asked_for(redivis, tmp_path):
    f = tmp_path / "refs.bib"
    got = eco.save_bibtex(["b"], f)
    # keyed by the deposit's first table (a); b has no cached entry, so one is built from its row
    assert got[0].startswith("@misc{a,\n  author = {B. Author},\n  title = {Birds \\& nets},")
    assert eco.cite(["a"], "bibtex", eco=False)[0].startswith("@misc{a,\n  title = {Tapirs data}")
    assert got[1].startswith("@misc{eco_v3,")
    assert f.read_text().count("@misc{") == 2
    both = eco.cite(["a", "c"], "bibtex", eco=False)
    assert [e.split(",")[0] for e in both] == ["@misc{a", "@article{a_paper", "@misc{c"]
    assert "author = {C. Author}" in both[2] and "year = {2022}" in both[2]
    assert "note = {Distributed as eco table c; licence CC-BY-NC-4.0}" in both[2]
