"""Cite the sources behind tables."""
from __future__ import annotations

import datetime
import re
import warnings

import pandas as pd

from . import _config as C
from . import _meta as M
from . import _version as V
from ._fetch import table_names

_URL = re.compile(r"https?://\S+")
_TRAIL = re.compile(r"[\s.,;]+$")
_PAPER_KEY = re.compile(r"^\s*@[A-Za-z]+\{[^,]*_paper,")
_KEY = re.compile(r"^\s*(@[A-Za-z]+)\{[^,]*,")


def _norm(x: str) -> str:
    return _TRAIL.sub("", _URL.sub("", x).lower())


def _pieces(x: str) -> list:
    return re.split(r"\n\n(?=@)", x) if x else []


def _rekey(entry: str, key: str) -> str:
    return _KEY.sub(lambda m: f"{m.group(1)}{{{key},", entry, count=1)


def _misc_bibtex(r: dict, key: str) -> str:
    def g(n):
        v = r.get(n)
        return None if v is None or pd.isna(v) or str(v) == "" else str(v)

    def esc(x):
        return None if x is None else re.sub(r"([&%#])", r"\\\1", x)

    doi = g("doi_data") or g("doi_paper")
    note = f"Distributed as eco table {r['table']}" + (f"; licence {g('spdx')}" if g("spdx") else "")
    fields = {"author": esc(g("creator")), "title": esc(g("title")),
              "year": esc((g("pub_date") or "")[:4]),
              "doi": esc(M.clean_doi(pd.Series([doi])).iloc[0]) if doi else None,
              "url": g("source_url"), "note": esc(note)}
    body = ",\n".join(f"  {k} = {{{v}}}" for k, v in fields.items() if v)
    return f"@misc{{{key},\n{body}\n}}"


def cite_entries(b: pd.DataFrame, tables: list, fmt: str) -> list:
    """The entries for `tables`, deduplicated: deposits by the deposit id,
    papers by DOI (or, with no DOI, by the reference text). `b` is the whole
    biblio, so a deposit's key is the same whichever of its tables are asked for."""
    b = b.reset_index(drop=True)
    dep_id = M.deposit_id(b)
    cit, ref, bib = M._col(b, "citation"), M._col(b, "reference"), M._col(b, "bibtex")
    dpaper, ddata = M.clean_doi(M._col(b, "doi_paper")), M.clean_doi(M._col(b, "doi_data"))
    # a paper is a separate entry when it has its own DOI, or (no DOI) a reference
    # that is not just the deposit's citation restated (R package data cite the paper)
    restated = [bool(r) and _norm(c).startswith(_norm(r)) for c, r in zip(cit, ref)]
    has_paper = [(bool(p) and p != d) or (not p and bool(r) and not rs)
                 for p, d, r, rs in zip(dpaper, ddata, ref, restated)]
    paper_id = [("doi:" + p if p else "ref:" + r) if h else None
                for p, r, h in zip(dpaper, ref, has_paper)]
    # deposits with a DOI group by it; without one (an R package's example data,
    # one source URL for many datasets) each distinct citation is its own source
    dep = [d if dd else "cit:" + c for d, dd, c in zip(dep_id, ddata, cit)]
    names = list(b["table"])
    sel = [t in set(tables) for t in names]

    def key_of(group, gid):
        return min(t for t, g in zip(names, group) if g == gid)

    out = []          # (sort text, entry)
    for gid in dict.fromkeys(d for d, s in zip(dep, sel) if s):
        i = next(k for k, (d, s) in enumerate(zip(dep, sel)) if s and d == gid)
        text = cit[i] or names[i]
        if fmt == "text":
            entry = text
        else:
            p = [x for x in _pieces(bib[i]) if not _PAPER_KEY.match(x)]
            key = key_of(dep, gid)
            entry = _rekey(p[0], key) if p else _misc_bibtex(b.iloc[i].to_dict(), key)
        out.append((text, entry))
    for gid in dict.fromkeys(p for p, s in zip(paper_id, sel) if s and p is not None):
        i = next(k for k, (p, s) in enumerate(zip(paper_id, sel)) if s and p == gid)
        text = ref[i] or "https://doi.org/" + dpaper[i]
        if fmt == "text":
            entry = text
        else:
            p = [x for x in _pieces(bib[i]) if _PAPER_KEY.match(x)]
            if not p:          # no cached entry for the paper: the deposit's entry carries the data
                continue
            entry = _rekey(p[0], key_of(paper_id, gid) + "_paper")
        out.append((text, entry))
    return [e for _, e in sorted(out, key=lambda te: te[0].lower())]


def self_citation(fmt: str) -> str:
    """eco itself, at the version being read. Offline, the version is left out."""
    try:
        v = V.version(quiet=True)
    except Exception:
        v = None
    ver = str(v["eco_version"]) if v and v["eco_version"] is not None else None
    year = v["released"][:4] if v and v["released"] else str(datetime.date.today().year)
    title = "eco: a warehouse of ecological detection data"
    if fmt == "text":
        return f"Domingue, B. W. ({year}). {title}" + (f" (version {ver})" if ver else "") + f". {C.SITE}"
    return ("@misc{eco" + (f"_v{ver}" if ver else "") + ",\n"
            "  author = {Domingue, Benjamin W.},\n"
            f"  title = {{{title}}},\n"
            f"  year = {{{year}}},\n"
            + (f"  version = {{{ver}}},\n" if ver else "") +
            f"  url = {{{C.SITE}}},\n"
            "  note = {Cite the original deposits and papers as well; see eco.cite() in the Python package}\n}")


def cite(tables, format: str = "text", file=None, eco: bool = True) -> list:
    """Cite the sources behind tables.

    Every eco table rests on fieldwork by the people who deposited it. Cite the
    original deposits and papers for the tables you used, and eco as well.

    Returns one entry per source deposit and one per paper, not one per table:
    tables built from the same deposit share an entry. An entry's BibTeX key is
    the name of the deposit's first table (over the whole corpus, so it does
    not depend on which tables you pass), and `<that>_paper` for its paper.
    The last entry is eco itself at the version read; `eco=False` leaves it out.

    tables : names, or a DataFrame with a `table` column (as from `filter`).
    format : "text" (a reference list) or "bibtex".
    file   : path to write to; the entries are returned either way.
    """
    if format not in ("text", "bibtex"):
        raise ValueError('format is "text" or "bibtex"')
    names = table_names(tables)
    b = M.biblio()
    have = set(b["table"])
    missing = [t for t in names if t not in have]
    if missing:
        warnings.warn("no bibliography row for: " + ", ".join(missing), stacklevel=2)
    entries = cite_entries(b, [t for t in names if t in have], format)
    if eco:
        entries.append(self_citation(format))
    if file is not None:
        with open(file, "w", encoding="utf-8") as f:
            f.write("\n\n".join(entries) + "\n")
    return entries


def save_bibtex(tables, file=None) -> list:
    """`cite(tables, "bibtex", file)`."""
    return cite(tables, "bibtex", file)
