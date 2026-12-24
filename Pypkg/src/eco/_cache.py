"""The disk cache: every downloaded table, filed by dataset and Redivis version."""
from __future__ import annotations

import os
import shutil
import sys
import tempfile
from pathlib import Path

import pandas as pd

from . import _config as C
from . import _http as H
from . import _state as S


def cache_dir() -> str:
    """Where fetched tables are kept.

    A released Redivis version never changes, so a cached file is good until
    you delete it. `ECO_CACHE_DIR` moves the cache; `ECO_CACHE=0` or
    `eco.use_cache(False)` bypasses it for a session.
    """
    d = os.environ.get("ECO_CACHE_DIR", "")
    if d:
        return os.path.expanduser(d)
    if sys.platform == "win32":
        base = os.environ.get("LOCALAPPDATA") or str(Path.home() / "AppData" / "Local")
    elif sys.platform == "darwin":
        base = str(Path.home() / "Library" / "Caches")
    else:
        base = os.environ.get("XDG_CACHE_HOME") or str(Path.home() / ".cache")
    return os.path.join(base, "eco")


def use_cache(enabled: bool | None = True) -> None:
    """Turn the disk cache on or off for this session; `None` follows `ECO_CACHE` again."""
    S.cache_enabled = enabled


def cache_enabled() -> bool:
    if S.cache_enabled is not None:
        return bool(S.cache_enabled)
    return os.environ.get("ECO_CACHE", "1").lower() not in ("0", "false", "no", "off")


def cache_path(dataset: C.Dataset, tag: str, table: str) -> str:
    return os.path.join(cache_dir(), dataset.name, H.tag_path(tag), table + ".csv")


def table_file(dataset: C.Dataset, table: str, tag: str) -> str:
    """The CSV for one table at one tag, from disk when cached."""
    path = cache_path(dataset, tag, table)
    if cache_enabled() and os.path.exists(path):
        return path
    if cache_enabled():
        dest = path
    else:
        fd, dest = tempfile.mkstemp(suffix=".csv")
        os.close(fd)
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    tmp = dest + ".part"
    H.download_rows(dataset, table, tag, tmp)
    os.replace(tmp, dest)
    return dest


def read_table(dataset: C.Dataset, table: str, tag: str) -> pd.DataFrame:
    path = table_file(dataset, table, tag)
    try:
        return H.read_csv(path)
    finally:
        if not cache_enabled() and os.path.exists(path):
            os.unlink(path)


def cache_info() -> pd.DataFrame:
    """What the cache holds: `dataset`, `version`, `table`, `bytes`, `cached`."""
    root = Path(cache_dir())
    rows = []
    if root.is_dir():
        for f in sorted(root.glob("*/*/*.csv")):
            st = f.stat()
            rows.append({"dataset": f.parts[-3], "version": f.parts[-2].replace("_", "."),
                         "table": f.stem, "bytes": st.st_size,
                         "cached": pd.Timestamp(st.st_mtime, unit="s")})
    return pd.DataFrame(rows, columns=["dataset", "version", "table", "bytes", "cached"])


def clear_cache(dataset: str | None = None) -> int:
    """Delete cached tables (of one dataset, or all). Returns the number of files removed."""
    d = Path(cache_dir())
    if dataset is not None:
        d = d / dataset
    if not d.is_dir():
        return 0
    n = sum(1 for f in d.rglob("*") if f.is_file())
    shutil.rmtree(d)
    return n
