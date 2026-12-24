"""Versions.

Redivis versions each dataset separately (the core shards `eco`, `eco_2`, ...
and `eco_meta`); the repository's releases/manifest.csv pairs them into numbered
eco versions, one `<dataset>_redivis_version` column each. By default every read
goes to the current release of each dataset. `set_version(n)` pins every dataset
to the tags the manifest records for eco version n; a core shard with no tag
there was not part of that version.
"""
from __future__ import annotations

import os
import sys
import tempfile

import pandas as pd

from . import _config as C
from . import _http as H
from . import _state as S


def say(*parts: str) -> None:
    """A message for the person, on stderr, as R's message() is."""
    print("".join(parts), file=sys.stderr)


def manifest() -> pd.DataFrame:
    """The release manifest: one row per eco version.

    When it was released, which Redivis versions of the core shards and
    `eco_meta` it is, how many tables, and a note. Read from the repository
    (`releases/manifest.csv`).
    """
    if S.manifest is None:
        fd, tmp = tempfile.mkstemp(suffix=".csv")
        os.close(fd)
        try:
            H.download(C.MANIFEST_URL, tmp, what="the release manifest")
            m = pd.read_csv(tmp, dtype=str, keep_default_na=False)
        finally:
            if os.path.exists(tmp):
                os.unlink(tmp)
        m["eco_version"] = m["eco_version"].astype(int)
        S.manifest = m
    return S.manifest.copy()


def set_version(version: int) -> dict:
    """Pin reads to an eco version.

    Afterwards every fetch and every metadata read goes to the Redivis versions
    that eco version consisted of, so a script reproduces what it read then.
    `reset_version()` returns to the current releases; `version()` says what
    is in force. Returns the manifest row pinned, as a dict.
    """
    m = manifest()
    row = m[m["eco_version"] == int(version)]
    if len(row) != 1:
        raise H.EcoError(f"no eco version {version}; eco.manifest() lists "
                         + ", ".join(str(v) for v in m["eco_version"]))
    pin = row.iloc[0].to_dict()
    if not pin.get(C.manifest_col(C.META)):
        say(f"eco version {version} has no eco_meta release of its own; "
            "metadata reads use the current eco_meta release")
    S.pin = pin
    S.clear_session_cache()
    return dict(pin)


def reset_version() -> None:
    """Return to reading the current release of every dataset."""
    S.pin = None
    S.clear_session_cache()


def tag_for(dataset: C.Dataset) -> str | None:
    """Tag to read `dataset` at: the pin's, or None (current release)."""
    if S.pin is None:
        return None
    tag = S.pin.get(C.manifest_col(dataset))
    return tag if isinstance(tag, str) and tag else None


def _ever_released(dataset: C.Dataset) -> bool:
    try:
        m = manifest()
    except H.EcoError:
        return False
    col = C.manifest_col(dataset)
    return col in m.columns and bool((m[col].fillna("") != "").any())


def core_tags() -> dict:
    """The tag of every core shard in the version being read; None for a shard
    that is not part of it.

    Pinned: the manifest row's tags. Current: each shard's latest release. A
    shard Redivis will not show anonymously is skipped only when the manifest
    has never recorded a release of it (registered before its first release);
    any other failure is an error, so a network problem never silently drops a
    shard.
    """
    if "core_tags" in S.memo:
        return S.memo["core_tags"]
    tags = {}
    for d in C.CORES:
        if S.pin is not None:
            tags[d.name] = tag_for(d)
            continue
        try:
            tags[d.name] = str(H.dataset_props(d)["version"]["tag"])
        except H.EcoError:
            if d.name == C.CORES[0].name or _ever_released(d):
                raise
            tags[d.name] = None
    S.memo["core_tags"] = tags
    return tags


def cores_in_force() -> list:
    """The core shards in the version being read, newest first."""
    tags = core_tags()
    return [d for d in reversed(C.CORES) if tags[d.name] is not None]


def resolved_tag(dataset: C.Dataset) -> str:
    """The tag actually being read (resolves "current" to a real tag)."""
    if C.is_core(dataset):
        tag = core_tags()[dataset.name]
        if tag is None:
            raise H.EcoError(f"Redivis {dataset.name} is not part of the eco version being read")
        return tag
    tag = tag_for(dataset)
    if tag is not None:
        return tag
    return str(H.dataset_props(dataset)["version"]["tag"])


def version(quiet: bool = False) -> dict:
    """Which versions are being read.

    Returns a dict with `eco_version` (the eco version these Redivis versions
    are, or None when they match no manifest row), one entry per core shard
    (its Redivis tag in force, None when the shard is not part of this
    version), `eco_meta`, `released` (that release's date) and `pinned`.
    Prints a one-line summary unless `quiet`.
    """
    cores = core_tags()
    meta = resolved_tag(C.META)
    m = manifest()
    match = pd.Series(True, index=m.index)
    for d in C.CORES:
        col = C.manifest_col(d)
        have = m[col].fillna("") if col in m.columns else pd.Series("", index=m.index)
        match &= have == (cores[d.name] or "")
    hit = m[match]
    out = {"eco_version": int(hit["eco_version"].iloc[-1]) if len(hit) else None}
    out.update(cores)
    out.update(eco_meta=meta, released=hit["date"].iloc[-1] if len(hit) else None,
               pinned=S.pin is not None)
    if not quiet:
        shown = ", ".join(f"{k} {v}" for k, v in cores.items() if v is not None)
        say("pinned to " if out["pinned"] else "reading current release: ",
            "" if out["eco_version"] is None else f"eco v{out['eco_version']} ",
            f"(Redivis {shown}, eco_meta {meta})",
            f", released {out['released'][:10]}" if out["released"] else "")
    return out
