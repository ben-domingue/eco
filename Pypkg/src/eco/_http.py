"""One thin layer over the Redivis REST API, anonymous.

    GET /datasets/<owner>.<dataset>[:<tag>]             dataset properties (version tag)
    GET /datasets/<owner>.<dataset>[:<tag>]/tables      table listing (paged)
    GET /tables/<owner>.<dataset>[:<tag>].<table>/rows?format=csv   the data

No token is needed for a dataset whose public access level is "data"; Redivis
refuses results over 100 MB, and a table over that goes through the redivis
client with a login (`_auth.py`). Every network read in the package goes
through `get()` here, which is what the tests replace.
"""
from __future__ import annotations

import json
import os
import shutil
import urllib.error
import urllib.parse
import urllib.request

import pandas as pd

from . import _config as C
from . import _state as S


class EcoError(RuntimeError):
    """A problem the user can act on: no such table, no network, no login."""


def user_agent() -> str:
    from . import __version__
    return f"eco-python/{__version__} (https://github.com/ben-domingue/eco)"


def get(url: str, dest: str) -> None:
    """Download `url` to the file `dest`. The one place the network is touched."""
    req = urllib.request.Request(url, headers={"User-Agent": user_agent()})
    with urllib.request.urlopen(req, timeout=120) as r, open(dest, "wb") as f:
        shutil.copyfileobj(r, f)


def download(url: str, dest: str, what: str | None = None) -> str:
    try:
        get(url, dest)
    except (urllib.error.URLError, OSError) as e:
        if os.path.exists(dest):
            os.unlink(dest)
        raise EcoError(f"could not download {what or url} from Redivis: {e}\n"
                       "  (is the network up? is the table in a released version of the dataset?)") from None
    return dest


def get_json(path: str, query: dict | None = None):
    import tempfile
    url = C.API + path
    if query:
        url += "?" + urllib.parse.urlencode(query)
    fd, tmp = tempfile.mkstemp(suffix=".json")
    os.close(fd)
    try:
        download(url, tmp, what=path)
        with open(tmp, encoding="utf-8") as f:
            return json.load(f)
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)


def tag_path(tag: str | None) -> str | None:
    """"v1.0" -> "v1_0", the form Redivis takes inside a path."""
    return None if tag is None else tag.replace(".", "_")


def dataset_ref(dataset: C.Dataset, tag: str | None = None) -> str:
    ref = f"{C.OWNER}.{dataset.name}:{dataset.ref}"
    return ref if tag is None else f"{ref}:{tag_path(tag)}"


def dataset_props(dataset: C.Dataset, tag: str | None = None) -> dict:
    """Properties of a dataset at a tag (None = current release). Memoised."""
    key = f"dataset:{dataset.name}:{tag or 'current'}"
    if key not in S.memo:
        p = get_json("/datasets/" + dataset_ref(dataset, tag))
        got = str((p.get("version") or {}).get("tag"))
        if tag is not None and got != tag:
            raise EcoError(f"Redivis resolved {dataset.name} {tag} to {got}; "
                           "that version does not exist or is not released")
        S.memo[key] = p
    return S.memo[key]


def table_listing(dataset: C.Dataset, tag: str | None = None) -> pd.DataFrame:
    """Every table in a dataset at a tag: name, rows, bytes, hash, updated."""
    key = f"tables:{dataset.name}:{tag or 'current'}"
    if key in S.memo:
        return S.memo[key]
    path = "/datasets/" + dataset_ref(dataset, tag) + "/tables"
    rows, token = [], None
    while True:
        q = {"maxResults": 500}
        if token:
            q["pageToken"] = token
        page = get_json(path, q)
        for r in page.get("results") or []:
            rows.append({"name": r["name"], "rows": r.get("numRows"), "bytes": r.get("numBytes"),
                         "hash": r.get("hash"), "updated": r.get("updatedAt")})
        token = page.get("nextPageToken")
        if not token:
            break
    res = pd.DataFrame(rows, columns=["name", "rows", "bytes", "hash", "updated"])
    res["rows"] = pd.to_numeric(res["rows"], errors="coerce")
    res["bytes"] = pd.to_numeric(res["bytes"], errors="coerce")
    res["updated"] = pd.to_datetime(pd.to_numeric(res["updated"], errors="coerce"), unit="ms", utc=True)
    res = res.sort_values("name", kind="stable").reset_index(drop=True)
    S.memo[key] = res
    return res


def download_rows(dataset: C.Dataset, table: str, tag: str, dest: str) -> str:
    """Download one table's rows as CSV into `dest`."""
    listing = table_listing(dataset, tag)
    row = listing[listing["name"] == table]
    if row.empty:
        raise EcoError(f"no table `{table}` in {dataset.name} {tag}. "
                       "eco.list_tables() shows what this version holds.")
    size = row["bytes"].iloc[0]
    if pd.notna(size) and size > C.ANON_CAP:
        from ._auth import download_rows_auth
        return download_rows_auth(dataset, table, tag, size, dest)
    url = f"{C.API}/tables/{dataset_ref(dataset, tag)}.{table}/rows?format=csv"
    return download(url, dest, what=table)


def read_csv(path: str) -> pd.DataFrame:
    # Only "" and "NA" are missing, as in the R package: pandas' default list
    # would also turn a taxon code or unit id of "NA"-like text ("None",
    # "null", "nan") into a missing value.
    return pd.read_csv(path, keep_default_na=False, na_values=["", "NA"], encoding="utf-8",
                       low_memory=False)
