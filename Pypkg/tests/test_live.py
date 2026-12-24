"""Online: the anonymous Redivis route. Skipped unless ECO_LIVE=1 (CI is offline by design)."""
import os

import pytest

import eco

pytestmark = [pytest.mark.live,
              pytest.mark.skipif(os.environ.get("ECO_LIVE") != "1", reason="set ECO_LIVE=1 to read Redivis")]


def test_corpus_and_metadata_agree():
    tabs = eco.list_tables()
    assert len(tabs) >= 600 and tabs["taxa"].all() and not tabs["table"].str.contains("__").any()
    for f in (eco.metadata, eco.biblio, eco.tags):
        assert set(f()["table"]) == set(tabs["table"])


def test_fetch_filter_and_pin():
    d = eco.fetch("schank_2015_tapir_occ")
    assert d.shape[0] == 1008 and eco.to_array(d)["y"].shape == (22, 72)
    assert eco.taxa(d)["taxon"].tolist() == ["TAPBAI"] and eco.periods(d) is None
    f = eco.filter(model_family="occupancy", response_type="detection", multi_species=False)
    assert "schank_2015_tapir_occ" in set(f["table"]) and (f["n_taxa"] == 1).all()
    eco.set_version(1)
    try:
        v = eco.version(quiet=True)
        assert v["pinned"] and v["eco"] == "v1.0" and len(eco.list_tables()) >= 6
    finally:
        eco.reset_version()
    assert eco.save_bibtex("schank_2015_tapir_occ")[0].startswith("@misc{schank_2015_tapir_occ,")
