"""Where the data lives.

The reference ids survive a rename on Redivis; the names are what people read.
Nothing here is a credential: the datasets are public at access level "data",
which is what makes the anonymous CSV route work.

The core tables are sharded (Redivis caps a dataset at 1000 tables), so `eco`,
`eco_2`, ... hold core tables with their side tables and a reader searches them
newest-first. The repository's `redivis_config.py` and the R package's
`Rpkg/R/config.R` carry the same list; `tools/check_config_parity.py` fails CI
when the three disagree.
"""
from __future__ import annotations

from typing import NamedTuple


class Dataset(NamedTuple):
    name: str
    ref: str


OWNER = "datapages"
#: Core shards, oldest first.
CORES = (
    Dataset("eco", "4j5q"),
    Dataset("eco_2", "3fnj"),
    Dataset("eco_3", "7j7b"),
)
META = Dataset("eco_meta", "241c")

#: Redivis refuses an unauthenticated rows request over 100 MB.
ANON_CAP = 100 * 1024 ** 2

API = "https://redivis.com/api/v1"

#: One row per eco version; maps it to the Redivis versions of every dataset.
MANIFEST_URL = "https://raw.githubusercontent.com/ben-domingue/eco/main/releases/manifest.csv"

SITE = "https://ben-domingue.github.io/eco/"

#: Side-table suffixes and the key column each carries.
SIDE_KEYS = {"__taxa": "taxon", "__periods": "period", "__units": "unit", "__traps": "trap",
             "__survey_taxa": "taxon"}


def manifest_col(dataset: Dataset) -> str:
    return f"{dataset.name}_redivis_version"


def is_core(dataset: Dataset) -> bool:
    return any(d.name == dataset.name for d in CORES)
