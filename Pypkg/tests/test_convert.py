"""The converters. Expected values were checked against the R package's
eco_to_array(), eco_to_ch(), order_eco() and eco_to_irw() on released tables."""
import numpy as np
import pandas as pd
import pytest

import eco


def occ():
    return pd.DataFrame({
        "unit": ["s2", "s2", "s1", "s1", "s1"], "taxon": "SP1", "y": [0, 1, 1, 0, 2],
        "period": [1, 1, 1, 1, 3], "occasion": [1, 2, 1, 2, 1],
        "unit_elev": [20, 20, 10, 10, 10], "obs_wind": [1.0, 2.0, 3.0, 4.0, 5.0],
        "obs_who": ["a", "b", "c", "d", "e"], "period_rain": [7, 7, 8, 8, 9], "taxon_mass": 4.5})


def test_to_array_pads_unsurveyed_cells_with_nan():
    a = eco.to_array(occ())
    assert a["site_ids"] == ["s2", "s1"] and a["taxa"] == ["SP1"]
    assert list(a["period"]) == [1, 1, 3] and list(a["occasion"]) == [1, 2, 1]
    np.testing.assert_array_equal(a["y"], [[0, 1, np.nan], [1, 0, 2]])
    np.testing.assert_array_equal(a["obs_covs"]["wind"], [[1, 2, np.nan], [3, 4, 5]])
    assert a["obs_covs"]["who"].tolist() == [["a", "b", None], ["c", "d", "e"]]
    assert a["site_covs"]["elev"].tolist() == [20, 10]
    np.testing.assert_array_equal(a["period_covs"]["rain"], [[7, np.nan, np.nan], [8, np.nan, 9]])
    assert a["taxon_covs"]["mass"].tolist() == [4.5]


def test_to_array_full_grid_and_order():
    a = eco.to_array(occ(), site_ids=["s1", "s2", "s3"], full_grid=True)
    assert list(a["period"]) == [1, 1, 2, 2, 3, 3] and list(a["occasion"]) == [1, 2] * 3
    assert a["y"].shape == (3, 6) and np.isnan(a["y"][2]).all() and np.isnan(a["y"][:, 2:4]).all()
    assert a["y"][0, 4] == 2 and np.isnan(a["site_covs"]["elev"][2])


def test_to_array_keeps_the_taxon_dimension():
    d = pd.DataFrame({"unit": ["s1", "s1", "s2", "s2"], "taxon": ["A", "B", "A", "B"], "y": [1, 0, 0, 3]})
    a = eco.to_array(d)
    assert a["y"].shape == (2, 1, 2) and a["y"][1, 0, 1] == 3
    one = eco.to_array(d[d["taxon"] == "A"], drop_species=False)
    assert one["y"].shape == (2, 1, 1)
    assert eco.to_array(d[d["taxon"] == "A"])["y"].shape == (2, 1)      # one occasion stays a column


def test_to_array_refuses_what_it_cannot_represent():
    d = occ()
    with pytest.raises(ValueError, match="trap"):
        eco.to_array(pd.concat([d.assign(trap="t1"), d.assign(trap="t2")]))
    d.loc[0, "unit_elev"] = 99
    with pytest.raises(ValueError, match="E5"):
        eco.to_array(d)


def cr():
    # i1 seen at 1 and 3, not at risk at 2; i2 marked at period 2; i3 rows end at period 2
    return pd.DataFrame({"unit": ["i1", "i1", "i2", "i2", "i3", "i3"], "taxon": "SP",
                         "y": [1, 1, 1, 0, 1, 1], "period": [1, 3, 2, 3, 1, 2],
                         "unit_sex": ["f", "f", "m", "m", "f", "f"]})


def test_to_ch_fills_cells_with_no_row():
    h = eco.to_ch(cr(), collapse_freq=False)
    assert h["ch"].tolist() == ["1.1", "010", "11."] and h["sex"].tolist() == ["f", "m", "f"]
    assert eco.to_ch(cr(), collapse_freq=False, fill={"gap": "x"})["ch"].tolist() == ["1x1", "010", "11."]
    assert eco.to_ch(cr(), collapse_freq=False, fill="0")["ch"].tolist() == ["101", "010", "110"]
    with pytest.raises(ValueError, match="E4.4"):
        eco.to_ch(cr(), fill=None)


def test_to_ch_collapses_and_splits_by_period():
    d = pd.DataFrame({"unit": ["a", "a", "b", "b", "c", "c", "a", "a"], "taxon": "SP",
                      "y": [1, 0, 1, 0, 0, 0, 0, 1], "period": [1, 1, 1, 1, 1, 1, 2, 2],
                      "occasion": [1, 2, 1, 2, 1, 2, 1, 2]})
    h = eco.to_ch(d[d["period"] == 1])
    assert h.to_dict("records") == [{"ch": "10", "freq": 2}, {"ch": "00", "freq": 1}]
    p = eco.to_ch(d, by_period=True)
    assert p.to_dict("records") == [{"period": 1, "ch": "10", "freq": 2}, {"period": 2, "ch": "01", "freq": 1}]
    assert len(eco.to_ch(d, by_period=True, drop_zero_sessions=False)) == 3


def test_order_eco():
    d = pd.DataFrame({"obs_w": [1, 2, 3], "y": [0, 1, 0], "unit_e": [5, 5, 6], "extra": 1,
                      "occasion": [2, 1, 1], "taxon": "T", "unit": ["b", "b", "a"]})
    o = eco.order_eco(d)
    assert list(o.columns) == ["unit", "taxon", "y", "occasion", "unit_e", "obs_w", "extra"]
    assert o[["occasion", "unit"]].values.tolist() == [[1, "a"], [1, "b"], [2, "b"]]


def test_to_irw_names_dates_and_traps():
    d = pd.DataFrame({"unit": ["i1", "i1", "i2"], "taxon": "SP", "y": [1, 0, 1], "trap": ["t1", "t2", "t1"],
                      "date": ["2020-01-02", "2020-01-02T03:04Z", None], "observer": "o",
                      "unit_sex": "f", "taxon_mass": 1.0, "period_yr": 2020, "obs_w": 1})
    i = eco.to_irw(d)
    assert list(i.columns) == ["id", "item", "resp", "date", "rater", "cov_sex", "itemcov_mass",
                               "periodcov_yr", "obs_w"]
    assert i["item"].tolist() == ["SP:t1", "SP:t2", "SP:t1"]
    assert i["date"].tolist()[:2] == [1577923200, 1577934240] and pd.isna(i["date"][2])
    assert "unit" in d.columns          # the input is not modified
