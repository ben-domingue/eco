"""The logged-in route, for tables over Redivis' 100 MB cap on anonymous requests.

Everything under the cap goes over the anonymous CSV endpoint in `_http.py`. A
table over it is read with the `redivis` client, which needs that package and a
Redivis login, and counts against the account's export quota. Nothing here
starts a login: the client's fallback is a browser flow that hangs in a script,
so the absence of a credential is reported, with what to do.
"""
from __future__ import annotations

import os
import re
from pathlib import Path

from . import _config as C
from . import _http as H
from ._version import say


def credentials_available() -> bool:
    """A Redivis token in the environment, or the client's cached login."""
    if os.environ.get("REDIVIS_API_TOKEN"):
        return True
    return (Path.home() / ".redivis" / "python_credentials").exists()


def mb(size: float) -> str:
    return f"{round(size / 1024 ** 2):,} MB"


def auth_problem(table: str, size: float) -> str | None:
    """Why the logged-in route cannot run here, or None when it can."""
    head = (f"`{table}` is {mb(size)} on Redivis, over the 100 MB that Redivis serves without a "
            "login. Tables this size need a free Redivis account.\n")
    try:
        import redivis  # noqa: F401
        have = True
    except ImportError:
        have = False
    login = ('python -c "import redivis; redivis.authenticate()"   (once; opens a browser), '
             "or set REDIVIS_API_TOKEN")
    if not have:
        return head + f'  1. pip install redivis\n  2. {login}\n  3. eco.fetch("{table}") again'
    if not credentials_available():
        return head + f'  1. {login}\n  2. eco.fetch("{table}") again'
    return None


def error_kind(msg: str) -> str:
    if re.search(r"401|invalid_token|unauthori[sz]ed|No credentials", msg, re.IGNORECASE):
        return "auth"
    if re.search(r"quota|429|rate.?limit|exceed", msg, re.IGNORECASE):
        return "quota"
    return "other"


def redivis_frame(dataset: C.Dataset, table: str, tag: str | None):
    """The one call into the redivis client. Separate so tests can stub it."""
    import redivis
    ds = redivis.organization(C.OWNER).dataset(f"{dataset.name}:{dataset.ref}", version=tag)
    return ds.table(table).to_pandas_dataframe()


def download_rows_auth(dataset: C.Dataset, table: str, tag: str, size: float, dest: str) -> str:
    """Download one table over the logged-in route and write it to `dest` as
    CSV, so the cache and the reader treat it like an anonymous download."""
    problem = auth_problem(table, size)
    if problem:
        raise H.EcoError(problem)
    say(f"eco: `{table}` is {mb(size)}; downloading with your Redivis login "
        "(counts against your export quota; cached afterwards)")
    try:
        df = redivis_frame(dataset, table, tag)
    except Exception as e:  # the client raises its own types
        msg = str(e)
        kind = error_kind(msg)
        if kind == "auth":
            raise H.EcoError(f"Redivis did not accept your login while reading `{table}`. "
                             "Log in again (redivis.authenticate(force_reauthentication=True)) "
                             "and try again.") from None
        if kind == "quota":
            raise H.EcoError(f"Redivis refused `{table}` on your account's export quota: {msg}") from None
        raise H.EcoError(f"could not download `{table}` from Redivis: {msg}") from None
    df.to_csv(dest, index=False, na_rep="")
    return dest
