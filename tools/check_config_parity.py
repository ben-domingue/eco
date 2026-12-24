#!/usr/bin/env python3
"""Do redivis_config.py, Rpkg/R/config.R and Pypkg name the same Redivis datasets?

The dataset names and reference ids are declared three times: for the pipeline,
and once per client package (the R package is installed from Rpkg/ and the
Python package from Pypkg/, and neither can read the repository at run time).
IRW's copies drifted undetected for months (irw#1733); this compares eco's
on every pull request: the owner, the core shards in order, and eco_meta.

    python3 tools/check_config_parity.py      # exit 0 if they agree, 1 if not
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import redivis_config as rc  # noqa: E402

R_CONFIG = ROOT / "Rpkg" / "R" / "config.R"
PY_CONFIG = ROOT / "Pypkg" / "src" / "eco" / "_config.py"
PAIR = re.compile(r'list\(\s*name\s*=\s*"([^"]+)"\s*,\s*ref\s*=\s*"([^"]+)"\s*\)')


def read_r(text: str) -> dict:
    text = "\n".join(line.split("#")[0] for line in text.splitlines())   # drop comments
    owner = re.search(r'^\.eco_owner\s*<-\s*"([^"]+)"', text, re.M)
    cores = re.search(r'^\.eco_cores\s*<-\s*list\((.*?)^\)', text, re.M | re.S)
    meta = re.search(r'^\.eco_meta\s*<-\s*(list\([^)]*\))', text, re.M)
    if not (owner and cores and meta):
        raise SystemExit(f"{R_CONFIG.relative_to(ROOT)}: could not find .eco_owner, .eco_cores and .eco_meta")
    return {"owner": owner.group(1), "cores": PAIR.findall(cores.group(1)),
            "meta": PAIR.findall(meta.group(1))[0]}


def read_pypkg() -> dict:
    """The Python package's own copy, read from its source (it imports only
    the standard library, so the package need not be installed; exec, not
    import, so a stale bytecode cache can never answer for the file)."""
    ns: dict = {"__name__": "_eco_pypkg_config"}
    exec(compile(PY_CONFIG.read_text(), str(PY_CONFIG), "exec"), ns)
    mod = type("cfg", (), ns)
    return {"owner": mod.OWNER, "cores": [(d.name, d.ref) for d in mod.CORES],
            "meta": (mod.META.name, mod.META.ref)}


def main() -> int:
    py = {"owner": rc.OWNER, "cores": [(d.name, d.ref) for d in rc.CORE_SHARDS],
          "meta": (rc.META.name, rc.META.ref)}
    others = {"Rpkg/R/config.R": read_r(R_CONFIG.read_text()),
              "Pypkg/src/eco/_config.py": read_pypkg()}
    bad = [f"{k}: redivis_config.py has {py[k]!r}, {where} has {got[k]!r}"
           for where, got in others.items() for k in py if py[k] != got[k]]
    for line in bad:
        print(f"config parity: {line}")
    if bad:
        print("Add a shard in all three files, in the same order (redivis_config.py says how).")
        return 1
    print(f"config parity: ok ({len(py['cores'])} core shard(s): {', '.join(n for n, _ in py['cores'])})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
