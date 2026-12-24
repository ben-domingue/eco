"""Session state: the pinned version and what has been read this session."""
from __future__ import annotations

#: The manifest row pinned by set_version(), as a dict; None reads current releases.
pin: dict | None = None
#: Memoised reads, cleared when the pin changes.
memo: dict = {}
#: Kept across a pin change.
manifest = None
cite_reminded = False
#: None: follow ECO_CACHE. True/False: set by eco.use_cache().
cache_enabled: bool | None = None


def clear_session_cache() -> None:
    memo.clear()
