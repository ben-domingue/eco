#!/usr/bin/env python3
"""Render one replication page from <table>/result.json and <table>/replicate.R.

Every page in the series shares this template, and every page carries its result
as <script type="application/json" id="eco-replication">, so a later index page
can read all of them. Usage: python3 replications/render.py <table>
"""
import html, json, sys
from pathlib import Path

here = Path(__file__).resolve().parent
SUMMARY_URL = "https://claude.ai/artifact/BMv5ndEDsanq3eCgibm3JM"  # the series summary artifact
FEEDBACK_URL = "https://github.com/ben-domingue/eco/issues/218"  # all feedback, series and individual studies
table = sys.argv[1]
d = here / table
r = json.loads((d / "result.json").read_text())
code = (d / "replicate.R").read_text()
e = lambda s: html.escape("" if s is None else str(s), quote=True)

VERD = {"match": "Matches", "near": "Near", "miss": "Misses", "coding": "Not comparable (coding)"}
OVER = {"match": "reproduced in full", "partial": "every row match or near", "miss": "at least one row missed"}

def fmt(x, dig):
    if x is None: return ""
    return f"{x:.{max(dig, 0)}f}" if isinstance(x, (int, float)) else str(x)

rows = r["rows"]
n, k = r["n_rows"], r["n_match"]
auth = r["paper"].split("(")[0]
_names = [a.split(",")[0].strip() for a in auth.replace(" & ", ", ").split(".,") if a.strip()]
_names = [n for n in (x.split(",")[0].strip() for x in auth.replace("&", ",").split(",")) if n and not all(len(p.strip(".")) <= 1 for p in n.split())]
_lead = _names[0] if len(_names) == 1 else (" & ".join(_names) if len(_names) == 2 else _names[0] + " et al.")
title_short = f"{_lead} {r['paper'].split('(')[1][:4]}" if "(" in r["paper"] else table
COORD = {"lebreton_1992_dipper_cjs", "kery_2005_mallard_count"}
ainote = ('<p class="ainote"><b>How this page was made.</b> ' + (
    "The coordinating Claude session (an AI) read the paper, wrote the targets, refit the models from the eco table and traced each gap itself, row by row, following the series' written method. "
    if table in COORD else
    "An AI agent (Claude) read the paper, wrote the targets, refit the models from the eco table and traced each gap, following the series' written method; a coordinating Claude session checked the page's main claims (each data problem and each eco issue was re-derived independently) but did not re-derive every row. ")
  + "No person has yet checked individual rows. " + f'Feedback: <a href="{FEEDBACK_URL}">GitHub issue #218</a>. Scripts: <a href="https://github.com/ben-domingue/eco/tree/replications/replications/{table}">branch <code>replications</code></a>.</p>')
headline = f"{k} of {n} published numbers reproduced from the eco table"
if r["overall"] == "match":
    headline = f"All {n} published numbers reproduced from the eco table"

# Picture: every scored row, as its difference from the published value in units of the paper's
# last printed digit. A match sits inside +-0.5 (the shaded band); the axis runs to +-5, and
# rows beyond that sit at the edge with their value written out.
LIM = 5.0
def dev(x):
    return (x["ours"] - x["published"]) / (10 ** -x["digits"])
def bar(x):
    u = dev(x); c = max(-LIM, min(LIM, u)); pos = 50 + 50 * c / LIM
    off = "" if abs(u) <= LIM else f' <b>{u:+.0f}</b>'
    return (f'<div class="pr v-{e(x["verdict"])}"><span class="pl">{e(x["param"])} <small>{e(x["model"])}</small></span>'
            f'<span class="tw"><span class="tr"><i class="zone"></i><i class="zero"></i><i class="our v-{e(x["verdict"])}" style="left:{pos:.2f}%"></i></span>'
            f'<span class="tk"><span style="left:0%">{x["published"] - LIM * 10 ** -x["digits"]:.{x["digits"]}f}</span><span style="left:50%">{x["published"]:.{x["digits"]}f}</span>'
            f'<span style="left:100%">{x["published"] + LIM * 10 ** -x["digits"]:.{x["digits"]}f}</span></span></span>'
            f'<span class="pv">{u:+.1f}{"" if x.get("diff_se") is None else f"<small>{x['diff_se']:+.1f} SE</small>"}</span></div>')
probs = rows
import csv as _csv
_iss = list(_csv.DictReader(open(d / "issues.csv"))) if (d / "issues.csv").exists() else []
issues_html = ("<h3>Fixes filed against eco</h3><ul>" + "".join(
    f'<li><a href="https://github.com/ben-domingue/eco/issues/{e(i["number"])}">eco issue #{e(i["number"])}</a>: {e(i["title"])}</li>' for i in _iss)
    + "</ul>") if _iss else ""

trs = "".join(
    f'<tr class="v-{e(x["verdict"])}"><td>{e(x["model"])}</td><td>{e(x["param"])}</td>'
    f'<td>{fmt(x["published"], x["digits"])}</td><td>{fmt(x.get("published_se"), 3)}</td>'
    f'<td>{fmt(x["ours"], x["digits"] + 2)}</td><td>{fmt(x.get("ours_se"), 3)}</td>'
    f'<td>{x["diff"]:+.{x["digits"] + 2}f}</td><td>{"" if x.get("diff_se") is None else f"{x['diff_se']:+.2f}"}</td><td><b>{VERD[x["verdict"]]}</b></td><td>{e(x["source"])}</td></tr>'
    for x in rows)
gaps = "".join(f'<li><b>{e(g["rows"])}</b> ({e(g["cause"]).replace("_", " ")}): {e(g["note"])}</li>' for g in r.get("gap_causes", []))
gaps = f"<ul>{gaps}</ul>" if gaps else "<p>None: every row matches.</p>"
uns = r.get("unscored") or []
uns_html = ('<div class="scroll"><table><thead><tr><th>Model</th><th>Quantity</th><th>Published</th><th>eco refit</th><th>Source</th><th>Note</th></tr></thead><tbody>'
    + "".join(f'<tr><td>{e(x.get("model"))}</td><td>{e(x.get("param"))}</td><td>{e(x.get("published"))}</td><td>{e(x.get("ours") or "not computed")}</td><td>{e(x.get("source"))}</td><td>{e(x.get("note"))}</td></tr>' for x in uns)
    + '</tbody></table></div>') if uns else "<p>None.</p>"
exc = r.get("excluded") or []
exc_html = "<ul>" + "".join(f'<li><b>{e(x.get("what"))}</b> ({e(x.get("source"))}): {e(x.get("reason"))}</li>' for x in exc) + "</ul>" if exc else "<p>None.</p>"
bad = [x for x in rows if x["verdict"] in ("near", "miss")]
callout = ("<div class=\"call\"><h2>Not reproduced</h2><ul>" + "".join(
    f'<li class="v-{e(x["verdict"])}"><b>{VERD[x["verdict"]]}</b> {e(x["param"])}, {e(x["model"])}: '
    f'published {fmt(x["published"], x["digits"])}, eco refit {fmt(x["ours"], x["digits"] + 2)}</li>' for x in bad)
    + "</ul><p class=\"mute\">Causes are under \u201cWhy any row differs\u201d below.</p></div>") if bad else \
    "<div class=\"call ok\"><h2>Every comparable published number reproduced</h2></div>"
blob = json.dumps(r, ensure_ascii=False).replace("</", "<\\/")

page = f"""<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Replication: {e(title_short)}</title>
<meta name="claude:search" content="A replication report: a published ecological analysis refit from an eco warehouse table, with every published estimate set beside the refit value and a verdict per row. A dot chart compares published and refit probabilities, a ruled table lists every number with its source page, and the R script is included. Also called a reproducibility check or re-analysis.">
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Spectral:wght@500&family=Inter:wght@400;600&display=swap" rel="stylesheet">
<style>
:root{{color-scheme:light dark;--bg:light-dark(#fff,#0d0e18);--ink:light-dark(#14110f,#ecebf2);--mute:light-dark(#5d5a63,#a3a1b0);--rule:light-dark(#d9d8de,#2b2c3d);--acc:light-dark(#1d2bd8,#8d97ff);--near:light-dark(#a35a00,#f0b25a);--miss:light-dark(#c1121f,#ff6b74);--pan:light-dark(#f4f4f7,#161828)}}
:root[data-theme=light]{{color-scheme:light}}:root[data-theme=dark]{{color-scheme:dark}}
*{{box-sizing:border-box;min-width:0}}
body{{margin:0;background:var(--bg);color:var(--ink);font:16px/1.55 Inter,system-ui,sans-serif;overflow-x:clip}}
.band{{padding:clamp(28px,4vw,56px) max(5vw,16px)}}
.wrap{{max-width:1240px;margin:0 auto}}
h1{{font:500 clamp(32px,5vw,50px)/1.05 Spectral,Georgia,serif;margin:0 0 14px;max-width:22ch}}
h2{{font:500 26px/1.15 Spectral,Georgia,serif;margin:0 0 12px}}
p{{max-width:70ch}} small,.mute{{color:var(--mute)}}
.top{{border-bottom:1px solid var(--rule)}}
.cite{{font-size:15px;color:var(--mute);max-width:80ch}}
.facts{{display:flex;flex-wrap:wrap;gap:8px 28px;margin:18px 0 0;padding:0;list-style:none;font-size:15px}}
.facts b{{display:block;font-size:13px;color:var(--mute);font-weight:400}}
.big{{font:500 clamp(56px,9vw,96px)/1 Spectral,Georgia,serif;color:var(--acc)}}
.hero{{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,2fr);gap:32px;align-items:start;margin-top:28px}}
@media(max-width:760px){{.hero{{grid-template-columns:minmax(0,1fr)}}}}
.pr{{display:grid;grid-template-columns:minmax(0,10em) minmax(0,1fr) 9.5em;gap:12px;align-items:center;padding:5px 0;border-bottom:1px solid var(--rule);font-size:14px}}
.pl small{{display:block;font-size:13px}}
.tr{{display:block;position:relative;height:22px;background:linear-gradient(90deg,var(--rule) 1px,transparent 1px) 0 0/10% 100%}}
.chart{{max-height:640px;overflow-y:auto}}
.tw{{display:block;padding:0 1.6em}}
.tk{{position:relative;display:block;height:14px;font-size:10.5px;line-height:14px;color:var(--mute);font-variant-numeric:tabular-nums}}
.tk span{{position:absolute;transform:translateX(-50%);white-space:nowrap}}
.tr i{{position:absolute;top:50%;transform:translate(-50%,-50%);border-radius:50%}}
.tr .zone{{left:45%;width:10%;height:100%;border-radius:0;transform:translateY(-50%);background:color-mix(in srgb,var(--acc) 18%,transparent)}}
.tr .zero{{left:50%;width:1px;height:100%;border-radius:0;background:var(--ink)}}
.tr .our{{width:14px;height:14px;border:2px solid var(--acc);background:var(--bg)}}
.tr .our.v-near{{border-color:var(--near)}}.tr .our.v-coding{{border-color:var(--mute)}}.tr .our.v-miss{{border-color:var(--miss)}}
.pv{{font-variant-numeric:tabular-nums;text-align:right;font-size:13px}}.pv small{{display:block;font-size:11.5px;color:var(--mute)}}
.key{{font-size:13px;color:var(--mute);margin-top:8px}}
.key i{{display:inline-block;vertical-align:middle;border-radius:50%;margin:0 4px 0 10px}}
.scroll{{overflow-x:auto}}
table{{border-collapse:collapse;width:100%;font-size:14px;font-variant-numeric:tabular-nums}}
th,td{{text-align:left;padding:7px 10px;border-bottom:1px solid var(--rule);white-space:nowrap}}
th{{font-weight:600;border-bottom:2px solid var(--ink)}}
tr.v-near td{{background:color-mix(in srgb,var(--near) 22%,transparent)}}
tr.v-miss td{{background:color-mix(in srgb,var(--miss) 22%,transparent)}}
tr.v-coding td{{background:color-mix(in srgb,var(--mute) 14%,transparent)}}tr.v-coding td b{{color:var(--mute)}}
tr.v-near td b{{color:var(--near)}}tr.v-miss td b{{color:var(--miss)}}
.ainote{{max-width:62rem;margin:22px auto 0;padding:10px 14px;font-size:13.5px;color:var(--mute);border-left:3px solid var(--rule)}}
.call li{{overflow-wrap:anywhere}}
.call{{margin:18px 0 6px;padding:14px 18px;background:color-mix(in srgb,var(--miss) 10%,var(--bg))}}
.call.ok{{background:color-mix(in srgb,var(--acc) 10%,var(--bg))}}
.call h2{{font-size:20px;margin:0 0 6px}}.call ul{{margin:0;padding-left:1.1em}}.call li{{margin:4px 0}}
.call li.v-near b{{color:var(--near)}}.call li.v-miss b{{color:var(--miss)}}.call p{{margin:8px 0 0;font-size:14px}}
.pr.v-near .pl,.pr.v-near .pv{{color:var(--near);font-weight:600}}.pr.v-miss .pl,.pr.v-miss .pv{{color:var(--miss);font-weight:600}}
.two{{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,340px),1fr));gap:28px}}
.pan{{background:var(--pan);padding:18px 20px}}
pre{{overflow-x:auto;background:var(--pan);padding:16px;font-size:13px;line-height:1.45}}
button{{font:inherit;font-size:15px;min-height:44px;padding:0 16px;border:1px solid var(--ink);background:var(--bg);color:var(--ink);cursor:pointer}}
button:focus-visible{{outline:3px solid var(--acc);outline-offset:2px}}
a{{color:var(--acc)}}
</style></head><body>
<header class="band top"><div class="wrap">
<p class="mute" style="margin:0 0 10px"><a href="{SUMMARY_URL}">← eco replication series: all papers</a> · {e(r["tier"])} tier · {e(r["family"])} · <a href="{FEEDBACK_URL}">Feedback on this replication: GitHub issue #218</a></p>
<h1>{e(headline)}</h1>
<p class="cite">{e(r["paper"])}{f' <a href="https://doi.org/{e(r["paper_doi"])}">doi:{e(r["paper_doi"])}</a>' if r.get("paper_doi") else ""}</p>
<ul class="facts"><li><b>eco table</b><code>{e(r["table"])}</code></li><li><b>eco version</b>{e(r["eco_version"])}</li><li><b>Engine</b>{e(r["engine"])}</li><li><b>Verdict</b>{e(OVER[r["overall"]])} ({100*r["n_match"]/max(r["n_rows"],1):.0f}% match)</li><li><b>Run</b>{e(r["run_date"])}</li></ul>
<div class="hero">
<div><div class="big">{k}/{n}</div><p>published numbers match to the digits the paper prints. A <em>near</em> row is within the published SE, or within 1% where no SE is printed.{f" {r.get('n_coding', 0)} coefficient(s) are <em>not comparable</em>: the paper codes their covariate differently, and the model's likelihood matches." if r.get("n_coding") else ""}</p>
{callout}
<p class="mute">{e(r.get("data_check", ""))}</p></div>
<div><div class="chart">{"".join(bar(x) for x in probs)}</div>
<p class="key">Every scored number: refit minus published, in units of the last digit the paper prints. Under each track: the published value at the centre and the values at the edges (±5 digits). Inside the shaded band (±0.5) the refit rounds to the published value; the axis runs to ±5 and values beyond sit at the edge. The number at the right is the difference in digits; under it, where the paper prints an SE, the difference in published SEs.</p></div>
</div></div>{ainote}</header>

<section class="band"><div class="wrap two">
<div class="pan"><h2>What the authors fit</h2><p>{e(r.get("authors_fit", ""))}</p></div>
<div class="pan"><h2>What we fit</h2><p>{e(r.get("we_fit", ""))}</p></div>
</div></section>

<section class="band" style="padding-top:0"><div class="wrap">
<h2>Every published number against the refit</h2>
<div class="scroll"><table><thead><tr><th>Model</th><th>Parameter</th><th>Published</th><th>SE</th><th>eco refit</th><th>SE</th><th>Difference</th><th>In published SEs</th><th>Verdict</th><th>Source in paper</th></tr></thead><tbody>{trs}</tbody></table></div>
</div></section>

<section class="band" style="padding-top:0"><div class="wrap">
<h2>Why any row differs</h2>{gaps}{issues_html}
</div></section>

<section class="band" style="padding-top:0"><div class="wrap two">
<div><h2>Printed but not scored</h2><p class="mute">Simulation-based numbers (bootstrap, MCMC): shown for completeness, no verdict.</p>{uns_html}</div>
<div><h2>Left out, and why</h2><p class="mute">Everything else the paper reports that this page does not compare.</p>{exc_html}</div>
</div></section>

<section class="band" style="padding-top:0"><div class="wrap">
<h2>The script</h2>
<p class="mute">Runs from the root of the eco repository; fetches the table from Redivis at the pinned eco version.</p>
<button id="copy" type="button">Copy script</button>
<pre id="code">{e(code)}</pre>
</div></section>
<script type="application/json" id="eco-replication">{blob}</script>
<script>{{
const b=document.getElementById('copy');
b.addEventListener('click',async()=>{{try{{await navigator.clipboard.writeText(document.getElementById('code').textContent);b.textContent='Copied'}}catch(err){{b.textContent='Copy failed: select the text below'}}}});
}}</script>
</body></html>
"""
(d / "index.html").write_text(page)
print(d / "index.html")
