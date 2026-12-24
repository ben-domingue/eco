"""Listing, shards, versions, metadata, fetch and the cache, against the offline Redivis."""
import os

import pandas as pd
import pytest

import eco
from eco import _auth
from eco import _config as C
from eco import _meta as M
from eco import _state as S


def test_shards_are_listed_together(redivis):
    t = eco.list_tables()
    assert list(t["table"]) == ["a", "b", "c"]
    assert list(t["dataset"]) == ["eco", "eco", "eco_2"]
    assert list(t["periods"]) == [False, False, True]
    assert t["taxa"].all() and not t["needs_login"].any()
    assert M.shard_of("c__periods").name == "eco_2"
    assert M.shard_of("zzz") is None


def test_metadata_is_limited_to_released_tables(redivis):
    for f in (eco.metadata, eco.tags, eco.biblio):
        d = f()
        assert list(d["table"]) == ["a", "b", "c"]
        assert d.attrs["unreleased"] == ["zz_unreleased"]
    assert eco.tag_options() == ["taxon_group", "response_type", "model_family", "unit_kind",
                                 "sampling_protocol", "design", "realm", "country"]
    assert eco.tag_options("realm").to_dict("records") == [{"tag": "Terrestrial", "count": 2},
                                                           {"tag": "Freshwater", "count": 1}]


def test_fetch_reads_the_tables_own_shard(redivis):
    d = eco.fetch("c")
    assert d.attrs == {"eco_table": "c", "eco_redivis_version": "v1.0", "eco_redivis_dataset": "eco_2"}
    both = eco.fetch(["a", "c"])
    assert list(both) == ["a", "c"] and len(both["a"]) == 3
    assert list(eco.fetch(eco.filter(taxon_group="Fish"))) == ["c"]
    with pytest.raises(eco.EcoError, match="no table"):
        eco.fetch("nope")


def test_only_empty_and_NA_are_missing(redivis):
    b = eco.fetch("b")
    assert list(b["unit"]) == ["i1", "i1", "None"]       # a unit called None stays a string
    assert list(b["taxon"]) == ["NA1"] * 3


def test_side_tables_are_sorted_and_absent_ones_are_none(redivis):
    assert list(eco.taxa("c")["taxon"]) == ["T", "Z"]
    assert list(eco.periods(eco.fetch("c"))["period"]) == [1, 2]
    assert eco.periods("a") is None and eco.traps("a") is None
    assert eco.taxa("a__taxa")["scientificName"][0] == "Aus bus"
    with pytest.raises(eco.EcoError, match="no table"):
        eco.units("nope")


def test_cache_is_used_and_can_be_bypassed(redivis):
    eco.fetch("a")
    n = len(redivis.calls)
    S.clear_session_cache()
    eco.fetch("a")
    assert not any("eco:4j5q:v1_1.a/rows" in u for u in redivis.calls[n:])
    info = eco.cache_info()
    assert info.loc[info["table"] == "a", "version"].item() == "v1.1"
    eco.use_cache(False)
    eco.fetch("a")
    assert any("eco:4j5q:v1_1.a/rows" in u for u in redivis.calls[n:])
    assert eco.clear_cache("eco") == 1
    assert os.path.isdir(eco.cache_dir()) and "eco" not in set(eco.cache_info()["dataset"])


def test_pin_and_reset(redivis):
    v = eco.version(quiet=True)
    assert v == {"eco_version": 3, "eco": "v1.1", "eco_2": "v1.0", "eco_meta": "v3.0",
                 "released": "2026-11-03T00:00:00Z", "pinned": False}
    eco.set_version(2)
    v = eco.version(quiet=True)
    assert v["pinned"] and v["eco_version"] == 2 and v["eco_2"] is None and v["eco_meta"] == "v2.0"
    assert list(eco.list_tables()["table"]) == ["a", "b"]       # eco_2 was not part of version 2
    assert list(eco.metadata()["table"]) == ["a", "b"]
    assert eco.fetch("a").attrs["eco_redivis_version"] == "v1.1"
    with pytest.raises(eco.EcoError, match="no table"):
        eco.fetch("c")
    eco.reset_version()
    assert not eco.version(quiet=True)["pinned"] and len(eco.list_tables()) == 3
    with pytest.raises(eco.EcoError, match="no eco version 999"):
        eco.set_version(999)


def test_a_failing_shard_is_an_error_not_a_smaller_corpus(redivis):
    redivis.down.add("eco_2")                    # eco_2 has a release in the manifest
    with pytest.raises(eco.EcoError, match="could not download"):
        eco.list_tables()


def test_an_unreleased_new_shard_is_skipped(redivis, monkeypatch):
    monkeypatch.setattr(C, "CORES", C.CORES + (C.Dataset("eco_9", "zzzz"),))
    redivis.down.add("eco_9")                    # never in the manifest
    assert list(eco.list_tables()["table"]) == ["a", "b", "c"]


def test_large_table_says_how_to_log_in(redivis, monkeypatch, tmp_path):
    redivis.bytes["a"] = C.ANON_CAP + 1
    assert eco.list_tables().set_index("table")["needs_login"].to_dict() == {"a": True, "b": False, "c": False}
    monkeypatch.delenv("REDIVIS_API_TOKEN", raising=False)
    monkeypatch.setattr(_auth.Path, "home", lambda: tmp_path)
    with pytest.raises(eco.EcoError, match="REDIVIS_API_TOKEN"):
        eco.fetch("a")
    monkeypatch.setenv("REDIVIS_API_TOKEN", "t")
    monkeypatch.setattr(_auth, "auth_problem", lambda table, size: None)
    monkeypatch.setattr(_auth, "redivis_frame",
                        lambda d, t, tag: pd.DataFrame({"unit": ["s1"], "taxon": ["SP1"], "y": [1]}))
    d = eco.fetch("a")
    assert d.shape == (1, 3) and d.attrs["eco_table"] == "a"

    def boom(d, t, tag):
        raise RuntimeError("401 invalid_token")
    monkeypatch.setattr(_auth, "redivis_frame", boom)
    eco.clear_cache()
    with pytest.raises(eco.EcoError, match="did not accept your login"):
        eco.fetch("a")


def test_info(redivis, capsys):
    out = eco.info()
    assert out["n_tables"] == 3 and out["n_deposits"] == 2 and out["n_units"] == 77
    row = eco.info("a")
    text = capsys.readouterr().out
    assert 'Data for "Tapirs"' in text and "40 units x 1 taxa" in text and "CC0-1.0" in text
    assert row["model_family"] == "Single-season occupancy" and row["spdx"] == "CC0-1.0"
    assert "coordinates coarsened" not in text
    eco.info("b")
    assert "coordinates coarsened" in capsys.readouterr().out
    with pytest.raises(eco.EcoError):
        eco.info("zz_unreleased")


def test_deposits(redivis):
    d = eco.list_deposits()
    assert d[["deposit", "n_tables", "tables"]].to_dict("records") == [
        {"deposit": "https://doi.org/10.5061/dryad.x1", "n_tables": 2, "tables": "a, b"},
        {"deposit": "https://example.org/fish", "n_tables": 1, "tables": "c"}]
    assert d.attrs["unreleased"] == ["https://doi.org/10.1/zz"]
