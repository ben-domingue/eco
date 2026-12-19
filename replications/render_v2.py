#!/usr/bin/env python3
"""Second-draft page for one replication, from <table>/result_v2.json (score_v2.py).

Leads with the paper-level verdict, the main analysis and its conclusion checks, and the data check;
the number-by-number comparison follows, grouped (main, supporting, illustrations). Writes
<table>/index_v2.html next to the first draft. Usage: python3 replications/render_v2.py <table>
"""
import html, json, re, sys
from pathlib import Path

here = Path(__file__).resolve().parent
SUMMARY_URL = "https://claude.ai/artifact/BMv5ndEDsanq3eCgibm3JM"
FEEDBACK_URL = "https://github.com/ben-domingue/eco/issues/218"
table = sys.argv[1]
d = here / table
r = json.loads((d / "result_v2.json").read_text())
code = (d / "replicate.R").read_text()
plan = r["plan"]; rows = r["rows"]; C = r["counts"]
e = lambda s: html.escape("" if s is None else str(s), quote=True)
fmt = lambda x, dig: "" if x is None else (f"{x:.{max(dig, 0)}f}" if isinstance(x, (int, float)) else str(x))

# the shared look of the series (render.py), plus the v2 additions
src = (here / "render.py").read_text()
css = src[src.index("<style>") + 7: src.index("</style>")].replace("{{", "{").replace("}}", "}")
css += """
.verdict{font:500 clamp(30px,4.4vw,44px)/1.1 Spectral,Georgia,serif;margin:0 0 6px}
.verdict.ok{color:var(--acc)}.verdict.part{color:var(--near)}.verdict.bad{color:var(--miss)}
.checks{list-style:none;padding:0;margin:10px 0}.checks li{padding:6px 0;border-bottom:1px solid var(--rule);font-size:15px}
.checks .y{color:var(--acc);font-weight:600}.checks .n{color:var(--miss);font-weight:600}
.checks small{display:block;color:var(--mute);font-size:13px}
.claims{margin:6px 0 0;padding-left:1.1em}.claims li{margin:4px 0}
.draft{background:color-mix(in srgb,var(--near) 14%,var(--bg));padding:10px 14px;font-size:14px;margin:0 0 16px;max-width:62rem}
.tr .our.v-exact{border-color:var(--acc);background:var(--acc)}
.tr .our.v-last_digit{border-color:var(--acc)}
.tr .our.v-derived{border-color:var(--acc);border-style:dashed}
.pr.v-miss .pl,.pr.v-miss .pv{color:var(--miss);font-weight:600}
.pv small{white-space:normal}
details{margin:14px 0}summary{cursor:pointer;font-weight:600;min-height:44px;display:flex;align-items:center}
summary:focus-visible{outline:3px solid var(--acc);outline-offset:2px}
.gt td,.gt th{text-align:right;padding:7px 6px}.gt td:first-child,.gt th:first-child{text-align:left}
tr.v-miss td{background:color-mix(in srgb,var(--miss) 18%,transparent)}
.lbl{display:inline-block;font-size:12px;padding:1px 6px;border:1px solid var(--rule);color:var(--mute);margin-left:6px}
"""

VNAME = {"exact": "exact", "last_digit": "last digit", "derived": "rounding carried through",
         "miss": "miss", "coding": "not comparable"}
VERDICT = {"reproduced": ("Reproduced", "ok", "The main analysis and its conclusions hold on the eco table."),
           "conclusions reproduced": ("Conclusions reproduced", "part", "The conclusions hold; some main-analysis numbers do not reproduce."),
           "not reproduced": ("Not reproduced", "bad", "At least one of the paper's conclusions does not hold on the eco table."),
           "data differ": ("Data differ", "bad", "The data the paper analysed and the data available differ; the replication stopped at the data check.")}
vt, vc, vs = VERDICT[r["paper_verdict"]]
auth = r["paper"].split("(")[0]
names = [n for n in (x.split(",")[0].strip() for x in auth.replace("&", ",").split(",")) if n and not all(len(p.strip(".")) <= 1 for p in n.split())]
lead = names[0] if len(names) == 1 else (" & ".join(names) if len(names) == 2 else names[0] + " et al.")
title_short = f"{lead} {r['paper'].split('(')[1][:4]}"

LIM = 5.0
def bar(x):
    u = (x["ours"] - x["published"]) / 10 ** -x["digits"]
    pos = 50 + 50 * max(-LIM, min(LIM, u)) / LIM
    off = f'<small>{e(VNAME[x["v2"]])}</small>'
    return (f'<div class="pr v-{e(x["v2"])}"><span class="pl">{e(x["param"])} <small>{e(x["model"])}</small></span>'
            f'<span class="tw"><span class="tr"><i class="zone"></i><i class="zero"></i><i class="our v-{e(x["v2"])}" style="left:{pos:.2f}%"></i></span>'
            f'<span class="tk"><span style="left:0%">{x["published"] - LIM * 10 ** -x["digits"]:.{x["digits"]}f}</span><span style="left:50%">{x["published"]:.{x["digits"]}f}</span>'
            f'<span style="left:100%">{x["published"] + LIM * 10 ** -x["digits"]:.{x["digits"]}f}</span></span></span>'
            f'<span class="pv">{u:+.1f}{off}</span></div>')

def rowtable(xs):
    trs = "".join(
        f'<tr class="v-{e(x["v2"])}"><td>{e(x["model"])}</td><td>{e(x["param"])}</td><td>{fmt(x["published"], x["digits"])}</td>'
        f'<td>{fmt(x["ours"], x["digits"] + 2)}</td><td>{e(x["otype"])}</td><td><b>{e(VNAME[x["v2"]])}</b></td>'
        f'<td style="white-space:normal;min-width:18em">{e(x.get("how") or (x.get("cause") or {}).get("note", ""))}</td><td>{e(x["source"])}</td></tr>' for x in xs)
    return ('<div class="scroll"><table><thead><tr><th>Model</th><th>Quantity</th><th>Published</th><th>eco refit</th>'
            f'<th>Type</th><th>Verdict</th><th>How</th><th>Source in paper</th></tr></thead><tbody>{trs}</tbody></table></div>')

G = plan["group_labels"]; GN = plan.get("group_notes", {})
REPRO = {"exact", "last_digit", "derived"}
def gsum(g):
    xs = [x for x in rows if x["group"] == g]
    return sum(1 for x in xs if x["v2"] in REPRO), len(xs)

# summary table: output types (rows) x parts of the paper (columns)
groups = list(r["by_group_type"])
SHORT = {"main": "Main", "supporting": "Supporting", "illustration": "Illustrations"}
types = sorted({t for g in r["by_group_type"].values() for t, v in g.items() if v["n"]})
cell = lambda g, t: (f'{v["repro"]}/{v["n"]}' if (v := r["by_group_type"][g].get(t, {"n": 0}))["n"] else "")
gt_rows = "".join(f'<tr><td>{e(t)}</td>' + "".join(f"<td>{cell(g, t)}</td>" for g in groups) + "</tr>" for t in types)
gt_rows += '<tr><td><b>All</b></td>' + "".join(f"<td><b>{gsum(g)[0]}/{gsum(g)[1]}</b></td>" for g in groups) + "</tr>"
gt = (f'<div class="scroll"><table class="gt"><thead><tr><th>Reproduced</th>{"".join(f"<th>{e(SHORT.get(g, G[g]))}</th>" for g in groups)}</tr></thead>'
      f'<tbody>{gt_rows}</tbody></table></div>')

checks = "".join(f'<li><span class="{"y" if c["agree"] else "n"}">{"Agrees" if c["agree"] else "Disagrees"}:</span> {e(c["label"])}<small>{e(c["detail"])}</small></li>' for c in r["checks"])
claims = "".join(f"<li>{e(c)}</li>" for c in plan["main_analysis"]["claims"])

gate = r.get("gate") or {}
gate_rows = "".join(
    f'<tr><td>{e(c["quantity"])}</td><td>{e(c["eco"])}</td><td>{e("" if c["deposit"] is None else c["deposit"])}</td>'
    f'<td>{e("" if c["paper"] is None else c["paper"])}</td><td>{e(c["outcome"]).replace("_", " ")}</td><td>{e(c["source"])}</td></tr>'
    for c in gate.get("checks", []))
data_rows = [x for x in rows if x["group"] == "data"]
gate_html = (f'<p><b>Data gate: {e(gate.get("status", "not run")).replace("_", " ")}.</b> eco is checked against the deposit it was built from, and both against what the paper says it analysed, before any model is scored.</p>'
             f'<div class="scroll"><table><thead><tr><th>Quantity</th><th>eco</th><th>Deposit</th><th>Paper</th><th>Outcome</th><th>Source</th></tr></thead><tbody>{gate_rows}</tbody></table></div>'
             + (f'<p>{e(GN.get("data", ""))} <b>{C["data_rows_equal"]} of {C["data_rows"]}</b> printed counts equal the eco table.</p>' if data_rows else "")
             + ("".join(f'<p class="mute" style="font-size:14px">{e(x["param"])}: paper {fmt(x["published"], x["digits"])}, eco {fmt(x["ours"], x["digits"])}</p>' for x in data_rows if x["v2"] != "exact") if 0 < len(data_rows) <= 12 else ""))

misses = [x for x in rows if x["v2"] == "miss" and x["group"] != "data"]
_mg = {}
for x in misses: _mg.setdefault(x["cause"]["note"] or id(x), []).append(x)
def _which(xs):
    # compact: quantity -> models; numbered models ("3: ...") collapse to their numbers
    out = {}
    for x in xs:
        m = x["model"]; mm = re.match(r"^(\d+):", m)
        out.setdefault(x["param"], []).append(int(mm.group(1)) if mm else m)
    def span(v):
        if all(isinstance(i, int) for i in v):
            v = sorted(v); parts = []; a = b = v[0]
            for i in v[1:] + [None]:
                if i is not None and i == b + 1: b = i; continue
                parts.append(f"{a}" if a == b else f"{a}-{b}"); a = b = i
            return "model" + ("s " if len(v) > 1 else " ") + ", ".join(parts)
        return ", ".join(map(str, v))
    return "; ".join(f"<b>{e(p)}</b> ({e(span(v))})" for p, v in out.items())
miss_html = "<ul>" + "".join(
    f'<li><span class="mute">{len(xs)} number{"s" if len(xs) > 1 else ""}:</span> {_which(xs)}. '
    f'<i>{e(xs[0]["cause"]["cause"]).replace("_", " ")}, {e(xs[0]["cause"]["evidence"])}</i>: {e(xs[0]["cause"]["note"])}</li>'
    for xs in _mg.values()) + "</ul><p class=\"mute\" style=\"font-size:13px\">Values are in the tables below.</p>" if misses else "<p>None.</p>"

def section(g, open_=False):
    xs = [x for x in rows if x["group"] == g]
    if not xs: return ""
    k, n = gsum(g)
    body = f'<p class="mute">{e(GN.get(g, ""))}</p><div class="chart">{"".join(bar(x) for x in xs)}</div>{rowtable(xs)}'
    return (f'<details{" open" if open_ else ""}><summary>{e(G[g])}: {k} of {n} reproduced</summary>{body}</details>')

opt = r.get("optimum") or []
opt_html = ""
if opt:
    nb = sum(o["state"] == "higher likelihood" for o in opt)
    trs_o = "".join(f'<tr><td>{e(o["model"])}</td><td>{o["published"]:g}</td><td>{o["ours"]:.1f}</td><td>{o["ours"] - o["published"]:+.1f}</td>'
                    f'<td><b>{e(o["state"])}</b></td></tr>' for o in opt)
    opt_html = (f'<section class="band" style="padding-top:0"><div class="wrap"><h2>The optimizer</h2>'
                f'<p>For <b>{nb} of {len(opt)}</b> models the refit reaches a higher likelihood than the paper reports, under the same model. '
                f'{e(plan["optimum"].get("note", ""))}</p><div class="scroll"><table><thead><tr><th>Model</th><th>Paper</th><th>Refit</th><th>Difference</th><th>Refit has</th></tr></thead>'
                f'<tbody>{trs_o}</tbody></table></div></div></section>')
exc = r.get("excluded") or []
exc_html = "<ul>" + "".join(f'<li><b>{e(x.get("what"))}</b> ({e(x.get("source"))}): {e(x.get("reason"))}</li>' for x in exc) + "</ul>" if exc else "<p>None.</p>"
iss_html = ""
if (d / "issues.csv").exists():
    import csv
    iss = list(csv.DictReader(open(d / "issues.csv")))
    iss_html = "<h3>Fixes filed against eco</h3><ul>" + "".join(f'<li><a href="https://github.com/ben-domingue/eco/issues/{e(i["number"])}">#{e(i["number"])}</a>: {e(i["title"])}</li>' for i in iss) + "</ul>"
WHO = ("The coordinating Claude session (an AI) read the paper, wrote the targets, refit the models from the eco table and traced each difference itself, row by row."
       if table in ("lebreton_1992_dipper_cjs", "kery_2005_mallard_count") else
       "An AI agent (Claude) read the paper, wrote the targets, refit the models from the eco table and traced each difference; the coordinating Claude session re-derived the main claims (here: the nesting contradiction in the paper's own QAICc table, and the data check) and wrote this page's analysis plan, but did not re-derive every row.")
blob = json.dumps(r, ensure_ascii=False).replace("</", "<\\/")

page = f"""<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Replication (draft 2): {e(title_short)}</title>
<meta name="claude:search" content="A replication report: a published ecological analysis refit from an eco warehouse table. Leads with a paper-level verdict, the main analysis and checks of its conclusions, and a data check; then every published number beside the refit value, grouped, with a verdict and the reason for each. Also called a reproducibility check or re-analysis.">
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Spectral:wght@500&family=Inter:wght@400;600&display=swap" rel="stylesheet">
<style>{css}</style></head><body>
<header class="band top"><div class="wrap">
<p class="mute" style="margin:0 0 10px"><a href="{SUMMARY_URL}">← eco replication series: all papers</a> · {e(r["tier"])} tier · {e(r["family"])} · <a href="{FEEDBACK_URL}">Feedback: GitHub issue #218</a></p>
<p class="draft"><b>Draft 2 of this page</b>, for discussion before the series adopts it. The fits are the same as in draft 1; what changed is how they are judged and shown: a paper-level verdict, a named main analysis with checks of its conclusions, a data check before scoring, and numerical rather than statistical tolerance (the 1-SE "near" verdict is gone). See "How numbers are judged" below.</p>
<p class="verdict {vc}">{e(vt)}</p>
<h1 style="font-size:clamp(22px,2.6vw,30px);max-width:46ch">{e(plan.get("summary") or vs)}</h1>
<p class="cite">{e(r["paper"])} <a href="https://doi.org/{e(r["paper_doi"])}">doi:{e(r["paper_doi"])}</a></p>
<ul class="facts"><li><b>eco table</b><code>{e(r["table"])}</code></li><li><b>eco version</b>{e(r["eco_version"])}</li><li><b>Engine</b>{e(r["engine"])}</li><li><b>Run</b>{e(r["run_date"])}</li></ul>
<div class="two" style="margin-top:26px">
<div class="pan"><h2>Main analysis</h2><p class="mute" style="margin:0">{e(plan["main_analysis"]["label"])}</p><ul class="claims">{claims}</ul>
<h3 style="margin:16px 0 0">Do the conclusions hold?</h3><ul class="checks">{checks}</ul>
<p class="mute" style="font-size:13px">{e(plan["main_analysis"]["named"])}</p></div>
<div class="pan"><h2>Every number, by part of the paper</h2>{gt}
<p style="font-size:14px">Of {C["scored"]} scored numbers: <b>{C["exact"]}</b> exact, <b>{C["last_digit"]}</b> within the last printed digit, <b>{C["derived"]}</b> reproduced once the paper's own rounding is carried through, <b>{C["miss"]}</b> miss{"es" if C["miss"] != 1 else ""}.</p>
<h3 style="margin:12px 0 4px">The misses</h3>{miss_html}</div>
</div>
<p class="ainote"><b>Who checked this.</b> {e(WHO)} No person has yet checked individual rows. Feedback: <a href="{FEEDBACK_URL}">GitHub issue #218</a>. Scripts: <a href="https://github.com/ben-domingue/eco/tree/replications/replications/{e(table)}">branch <code>replications</code></a>.</p>
</div></header>

<section class="band"><div class="wrap"><h2>Data check</h2>{gate_html}</div></section>
{opt_html}

<section class="band" style="padding-top:0"><div class="wrap">
<h2>Number by number</h2>
<p class="mute">Each track: the refit minus the published value, in units of the last digit the paper prints; the published value at the centre, ±5 digits at the edges. Filled dot: exact. Open dot: within the last digit. Dashed dot: reproduced once rounding is carried through (the paper computed it from its own rounded numbers; the "How" column shows the arithmetic). Red: miss.</p>
{section("main", True)}{section("supporting")}{section("illustration")}
</div></section>

<section class="band" style="padding-top:0"><div class="wrap two">
<div class="pan"><h2>What the authors fit</h2><p>{e(r.get("authors_fit", ""))}</p></div>
<div class="pan"><h2>What we fit</h2><p>{e(r.get("we_fit", ""))}</p></div>
</div></section>

<section class="band" style="padding-top:0"><div class="wrap">
<h2>How numbers are judged</h2>
<ul>
<li><b>Exact</b>: the refit, rounded to the digits the paper prints, equals the published value.</li>
<li><b>Last digit</b>: within one unit of the last printed digit, the size of a rounding difference. Deviance, log-likelihood and AIC rows may differ by up to 0.1, the size of a difference between optimizers.</li>
<li><b>Rounding carried through</b>: the paper computed the number from other printed, rounded numbers (a p-value from a printed chi-square, an AIC from a printed deviance and parameter count, an interval from a printed estimate and SE). The paper's formula applied to its printed inputs gives the printed value, and our values of those inputs are reproduced.</li>
<li><b>Miss</b>: anything else. Every miss carries a cause, and says whether the cause is demonstrated or only proposed.</li>
<li><b>Paper verdict</b>: <i>reproduced</i> when every main-analysis number is reproduced (or is a demonstrated error in the paper) and every conclusion check agrees; <i>conclusions reproduced</i> when the checks agree but some main-analysis number misses; <i>not reproduced</i> when a check disagrees; <i>data differ</i> when the data check stops the replication.</li>
<li>The main analysis is named before re-scoring, so the choice is not made after seeing the results.</li>
</ul>
{iss_html}
<h2>Left out, and why</h2>{exc_html}
</div></section>

<section class="band" style="padding-top:0"><div class="wrap">
<h2>The script</h2><p class="mute">Runs from the root of the eco repository; fetches the table from Redivis at the pinned eco version. Scoring: <code>replications/score_v2.py</code>.</p>
<button id="copy" type="button">Copy script</button><pre id="code">{e(code)}</pre>
</div></section>
<script type="application/json" id="eco-replication">{blob}</script>
<script>{{const b=document.getElementById('copy');b.addEventListener('click',async()=>{{try{{await navigator.clipboard.writeText(document.getElementById('code').textContent);b.textContent='Copied'}}catch(err){{b.textContent='Copy failed: select the text below'}}}});}}</script>
</body></html>
"""
(d / "index_v2.html").write_text(page)
print(d / "index_v2.html")
