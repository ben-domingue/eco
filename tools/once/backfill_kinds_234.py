"""One-off backfill for #234 PR B: periodKind, periodKindNote, stateKind (and a few
effortColumn / coordinatesCoarsened declarations) from notes/decisions/234_kinds_backfill.csv.

Patches, without a rebuild, both places that hold the dataset metadata:
  * the data/ script's dataset list (the authority: write_table() writes __dataset.json
    from it), by inserting `field = value, ` before each `occasionKind =` argument; scripts
    whose tables need different values are listed in HAND and edited by hand;
  * output/<table>__dataset.json, as text (jsonlite's layout does not round-trip through
    json.dumps), by inserting lines before the "occasionKind" key; nothing else changes,
    so coreMd5, summary, buildDate and standardVersion stay as built.
Run from the repo root: python3 tools/once/backfill_kinds_234.py [--json-only|--scripts-only]
"""
import csv, json, re, subprocess, sys
from collections import defaultdict
from pathlib import Path

CSV = Path("notes/decisions/234_kinds_backfill.csv")
ORDER = ["periodKind", "periodKindNote", "stateKind", "effortColumn", "coordinatesCoarsened"]
HAND = {  # tables of these scripts need different values, or several dataset lists: edited by hand
    "data/ahmbook_package_tables.R", "data/ahmbook_package_tables2.R",
    "data/cr_package_tables.R", "data/direnzo_2025_elcope_espadarana.R",
    "data/ipmbook_package_ms.R", "data/mellado_2021_carollia_ms.R", "data/rivera_2022_diel_msocc.R",
    "data/rpkg_cr_tables.R", "data/rpkg_misc_tables.R", "data/symons_2018_bunbury_dolphin.R",
    "data/thomas_2025_boreal_moose.R"}


def coarsened(v):
    return json.loads(v)


def r_lit(field, v):
    if field == "stateKind" and "+" in v:
        return "c(" + ", ".join(f'"{x}"' for x in v.split("+")) + ")"
    if field == "coordinatesCoarsened":
        o = coarsened(v)
        return f'list(value = {"TRUE" if o["value"] else "FALSE"}, method = {json.dumps(o["method"])})'
    return json.dumps(v)


def json_lines(field, v):
    if field == "stateKind" and "+" in v:
        return [f'  "{field}": [' + ", ".join(json.dumps(x) for x in v.split("+")) + "],"]
    if field == "coordinatesCoarsened":
        o = coarsened(v)
        return [f'  "{field}": {{', f'    "value": {"true" if o["value"] else "false"},',
                f'    "method": {json.dumps(o["method"], ensure_ascii=False)}', "  },"]
    return [f'  "{field}": {json.dumps(v, ensure_ascii=False)},']


def load():
    by_table = defaultdict(dict)
    for r in csv.DictReader(CSV.open()):
        by_table[r["table"]][r["field"]] = r["value"]
    return by_table


def patch_json(table, fields):
    p = Path(f"output/{table}__dataset.json")
    lines = p.read_text().split("\n")
    keys = {f'  "{f}":' for f in fields}
    assert not any(l.startswith(k) for l in lines for k in keys if not l.startswith('  "coordinatesCoarsened": null')), (table, "already has a field")
    nul = [n for n, l in enumerate(lines) if l == '  "coordinatesCoarsened": null,']
    inplace = "coordinatesCoarsened" in fields and nul   # replace a null where it stands, as a rebuild would
    if inplace:
        lines[nul[0]:nul[0] + 1] = json_lines("coordinatesCoarsened", fields["coordinatesCoarsened"])
    i = [n for n, l in enumerate(lines) if l.startswith('  "occasionKind":')]
    assert len(i) == 1, (table, i)
    new = [x for f in ORDER if f in fields and not (inplace and f == "coordinatesCoarsened") for x in json_lines(f, fields[f])]
    lines[i[0]:i[0]] = new
    p.write_text("\n".join(lines))
    got = json.loads(p.read_text())
    for f, v in fields.items():
        want = v.split("+") if (f == "stateKind" and "+" in v) else (coarsened(v) if f == "coordinatesCoarsened" else v)
        assert got[f] == want, (table, f)


def occ_positions(script):
    """(line, col) of each `occasionKind` argument name, from R's parser."""
    r = subprocess.run(["Rscript", "-e", f'pd <- getParseData(parse("{script}", keep.source = TRUE)); '
                        'k <- pd[pd$token == "SYMBOL_SUB" & pd$text == "occasionKind", ]; cat(paste(k$line1, k$col1), sep = "\\n")'],
                       capture_output=True, text=True, check=True)
    return [tuple(map(int, l.split())) for l in r.stdout.split("\n") if l.strip()]


def patch_script(script, fields):
    p = Path(script)
    lines = p.read_text().split("\n")
    pos = occ_positions(script)
    assert pos, script
    ins = "".join(f"{f} = {r_lit(f, fields[f])}, " for f in ORDER if f in fields and f != "coordinatesCoarsened")
    cc = fields.get("coordinatesCoarsened")
    if cc:
        hits = [n for n, l in enumerate(lines) if "coordinatesCoarsened = NA" in l]
        if hits:
            assert len(hits) == 1, script
            lines[hits[0]] = lines[hits[0]].replace("coordinatesCoarsened = NA", "coordinatesCoarsened = " + r_lit("coordinatesCoarsened", cc))
        else:
            ins += f"coordinatesCoarsened = {r_lit('coordinatesCoarsened', cc)}, "
    for ln, col in sorted(pos, reverse=True):
        s = lines[ln - 1]; b = col - 1
        assert s[b:].startswith("occasionKind"), (script, ln, col, s)
        lines[ln - 1] = s[:b] + ins + s[b:]
    p.write_text("\n".join(lines))
    subprocess.run(["Rscript", "-e", f'invisible(parse("{script}"))'], check=True, capture_output=True)


def main():
    by_table = load()
    scripts = defaultdict(dict)
    for t, f in by_table.items():
        s = json.loads(Path(f"output/{t}__dataset.json").read_text())["script"]
        scripts[s][t] = f
    if "--scripts-only" not in sys.argv:
        for t, f in by_table.items():
            patch_json(t, f)
        print(f"patched {len(by_table)} __dataset.json")
    if "--json-only" not in sys.argv:
        n = 0
        for s, tabs in sorted(scripts.items()):
            if s in HAND:
                continue
            vals = {tuple(sorted(f.items())) for f in tabs.values()}
            built = [t for t, j in ((p.name[:-14], json.loads(p.read_text())) for p in Path("output").glob("*__dataset.json")) if j["script"] == s]
            assert len(vals) == 1 and set(built) == set(tabs), (s, "tables differ: add to HAND")
            patch_script(s, next(iter(tabs.values())))
            n += 1
        print(f"patched {n} scripts; edit by hand: {sorted(HAND)}")


if __name__ == "__main__":
    main()
