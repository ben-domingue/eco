#!/usr/bin/env python3
"""Render the series summary page from registry.json and every <table>/result.json.

Usage: python3 replications/render_index.py   (writes replications/index.html)
"""
import html, json
from pathlib import Path

here = Path(__file__).resolve().parent
reg = json.loads((here / "registry.json").read_text())
e = lambda s: html.escape("" if s is None else str(s), quote=True)
res = {}
for s in reg:
    f = here / s["table"] / "result.json"
    if f.exists() and s.get("url"):
        res[s["table"]] = json.loads(f.read_text())

done = [s for s in reg if s["table"] in res]
rows_all = [x for s in done for x in res[s["table"]]["rows"]]
n_rows = len(rows_all); n_match = sum(x["verdict"] == "match" for x in rows_all)
n_near = sum(x["verdict"] == "near" for x in rows_all); n_cod = sum(x["verdict"] == "coding" for x in rows_all)
n_miss = n_rows - n_match - n_near - n_cod
causes = {}
for s in done:
    for g in res[s["table"]].get("gap_causes", []):
        if s["short"] not in causes.setdefault(g["cause"], []): causes[g["cause"]].append(s["short"])
CAUSE = {"eco_build": "eco build", "paper_error": "error in the paper", "unstated_choice": "choice the paper does not state",
         "software_default": "software default", "data_subset": "data subset", "other": "other"}
STAT = {"done": "Done", "in progress": "In progress", "paper in hand": "Paper in hand", "open access": "Open access, to fetch", "paper needed": "Paper needed"}

_cj = json.load(open(here / "costs.json"))
PCOST = {p: (a["tokens"] / len(a["papers"]), a["minutes"] / len(a["papers"]), [q for q in a["papers"] if q != p]) for a in _cj["agents"] for p in a["papers"]}
def cost_line(n):
    if n in PCOST:
        t, m, o = PCOST[n]
        return f'<p class="why">Cost: about {t/1000:,.0f}k tokens and {m:.0f} min ({"half of one agent run, shared with #" + ", #".join(map(str, o)) if o else "one agent run"})</p>'
    return '<p class="why">Cost: done by the coordinating session while the method was built; not measured separately</p>'

def card(s):
    r = res.get(s["table"])
    if r:
        k, n = r["n_match"], r["n_rows"]
        nn = sum(x["verdict"] == "near" for x in r["rows"]); nc = sum(x["verdict"] == "coding" for x in r["rows"]); nm = n - k - nn - nc
        bar = (f'<div class="bar"><i class="m" style="width:{100*k/n:.1f}%"></i><i class="n" style="width:{100*nn/n:.1f}%"></i>'
               f'<i class="x" style="width:{100*nm/n:.1f}%"></i></div>')
        cs = sorted({CAUSE.get(g["cause"], g["cause"]) for g in r.get("gap_causes", [])})
        why = f'<p class="why">Differences: {e(", ".join(cs))}</p>' if cs else '<p class="why">No differences</p>'
        return (f'<a class="card" href="{e(s["url"])}"><span class="num">{s["n"]}</span><b>{e(s["short"])}</b>'
                f'<span class="fam">{e(s["family"])} · <code>{e(s["table"])}</code></span>'
                f'<span class="score"><strong>{k}/{n}</strong> match{f", {nn} near" if nn else ""}{f", {nm} miss" if nm else ""}{f", {nc} not comparable" if nc else ""}</span>{bar}{why}{cost_line(s["n"])}'
                f'<span class="go">Open the replication</span></a>')
    return (f'<div class="card todo"><span class="num">{s["n"]}</span><b>{e(s["short"])}</b>'
            f'<span class="fam">{e(s["family"])} · <code>{e(s["table"])}</code></span>'
            f'<span class="score">{e(STAT.get(s["status"], s["status"]))}</span></div>')

def tier(t, title, blurb):
    ss = [s for s in reg if s["tier"] == t]
    nd = sum(s["table"] in res for s in ss)
    return (f'<section class="band"><div class="wrap"><h2>{title} <small>{nd} of {len(ss)} done</small></h2><p>{blurb}</p>'
            f'<div class="grid">{"".join(card(s) for s in ss)}</div></div></section>')

import csv as _csv
_dec = json.load(open(here / "decisions.json"))
dec_list = "".join(f'<li><b>{e(d["what"])}</b> — {e(d["status"])}' + (f' <a href="https://github.com/ben-domingue/eco/issues/{d["issue"]}">#{d["issue"]}</a>' if d["issue"] else "") + "</li>" for d in _dec)
_iss = []
for s_ in reg:
    p = here / s_["table"] / "issues.csv"
    if p.exists(): _iss += [(int(i["number"]), i["title"], s_["short"]) for i in _csv.DictReader(open(p))]
_seen = {n for n, _, _ in _iss}
_iss += [(d["issue"], d["what"], "Series") for d in _dec if d["issue"] and d["issue"] not in _seen]
def _first(t, n=220):
    import re as _re
    t = _re.split(r"(?<!\bp)(?<!\bpp)(?<!\bet al)(?<!\be\.g)(?<!\bi\.e)\. (?=[A-Z(])", t)[0]; return t if len(t) <= n else t[:n].rsplit(" ", 1)[0] + "…"
_found = {"paper_error": [], "software_default": []}
for s_ in reg:
    r_ = res.get(s_["table"])
    if not r_: continue
    for g in r_.get("gap_causes", []):
        if g["cause"] in _found: _found[g["cause"]].append((s_["short"], g["rows"], _first(g["note"])))
def _glist(k): return "".join(f'<li><b>{e(sh)}</b> ({e(rw)}): {e(nt)}</li>' for sh, rw, nt in _found[k]) or "<li>None so far.</li>"
paper_list, soft_list = _glist("paper_error"), _glist("software_default")
iss_list = "".join(f'<li><a href="https://github.com/ben-domingue/eco/issues/{n}">#{n}</a> {e(sh)}: {e(t)}</li>' for n, t, sh in sorted(_iss))
_c = json.load(open(here / "costs.json"))
_per = [(a["tokens"] / len(a["papers"]), a["minutes"] / len(a["papers"])) for a in _c["agents"]]
_np = sum(len(a["papers"]) for a in _c["agents"])
if _per:
    _tk = sorted(t for t, _ in _per); _mn = sorted(m for _, m in _per)
    _mean_t = sum(a["tokens"] for a in _c["agents"]) / _np; _mean_m = sum(a["minutes"] for a in _c["agents"]) / _np
    _rows = "".join(f'<tr><td>{", ".join("#" + str(p) for p in a["papers"])}</td><td>{a["tokens"]:,}</td><td>{a["minutes"]:.0f}</td><td>{a["tool_calls"]}</td><td>{a["tokens"]/len(a["papers"])/1000:,.0f}k</td><td>{a["minutes"]/len(a["papers"]):.0f}</td></tr>' for a in _c["agents"])
    _rows += f'<tr class="avg"><td>Average per paper</td><td></td><td></td><td>{sum(a["tool_calls"] for a in _c["agents"])/_np:.0f}</td><td>{_mean_t/1000:,.0f}k</td><td>{_mean_m:.0f}</td></tr>'
    _tiers = {}
    for x in reg:
        if x["n"] in PCOST: _tiers.setdefault(x["tier"], []).append(PCOST[x["n"]])
    _tier_txt = "; ".join(f"{t} tier {sum(v[0] for v in L)/len(L)/1000:,.0f}k tokens and {sum(v[1] for v in L)/len(L):.0f} minutes per paper ({len(L)} papers)" for t, L in sorted(_tiers.items()))
    _co = _c["coordinator"]
    cost_html = f"""<p>Each agent took one or two papers and worked unattended: it read the paper, wrote the targets, fit the models from eco, traced every gap and rendered the page. Measured so far over {_np} papers: <b>{_mean_t/1000:,.0f}k agent tokens and {_mean_m:.0f} minutes per paper</b> on average (range {_tk[0]/1000:,.0f}k to {_tk[-1]/1000:,.0f}k tokens, {_mn[0]:.0f} to {_mn[-1]:.0f} minutes). By tier: {_tier_txt}. Tokens are as the agent harness reports them; minutes are wall-clock, and agents run side by side (five at once here), so the calendar time for a batch is roughly the time of its slowest agent.</p>
<div class="scroll"><table class="cost"><thead><tr><th>Papers</th><th>Agent tokens</th><th>Minutes</th><th>Tool calls</th><th>Tokens per paper</th><th>Minutes per paper</th></tr></thead><tbody>{_rows}</tbody></table></div>
<p>On top of that, a coordinating session designed the method and the pages, replicated #1 and #2 itself, and checked, rendered and created the page for every agent's papers: {_co["output_tokens"]/1000:,.0f}k output tokens and {_co["cache_read_tokens"]/1e6:,.0f}M cached input tokens over {_co["minutes"]} minutes ({_co["span"]}). Most of that is one-off set-up; the recurring part is review, about one check of the agent's main claims and one page per paper.</p>
<p><b>For the whole corpus:</b> what drives cost is the number of printed numbers and models, not the model family: the two papers with 300 to 600 scored numbers (Betancur, Hastings) cost about 1.5 times the others. Papers fit only with Bayesian software cost little and yield little in this pilot (Blount). Fetching paywalled PDFs, and the rulings on what the issues mean, are human time and are not counted here.</p>"""
else: cost_html = "<p>No agent runs measured yet.</p>"
cause_list = "".join(f'<li><b>{e(CAUSE.get(c, c))}</b>: {e("; ".join(v))}</li>' for c, v in sorted(causes.items()))
page = f"""<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>eco replication series</title>
<meta name="claude:search" content="Summary of a series of replications: published ecological analyses refit from eco warehouse tables and checked number by number against the papers' own tables. States the replication rules, gives overall match rates and the causes of differences, and links to one report per paper, split into easy and hard tiers. Also called a reproducibility audit or re-analysis index.">
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Spectral:wght@500&family=Inter:wght@400;600&display=swap" rel="stylesheet">
<style>
:root{{color-scheme:light dark;--bg:light-dark(#fff,#0d0e18);--ink:light-dark(#14110f,#ecebf2);--mute:light-dark(#5d5a63,#a3a1b0);--rule:light-dark(#d9d8de,#2b2c3d);--acc:light-dark(#1d2bd8,#8d97ff);--near:light-dark(#a35a00,#f0b25a);--miss:light-dark(#c1121f,#ff6b74);--pan:light-dark(#f4f4f7,#161828)}}
:root[data-theme=light]{{color-scheme:light}}:root[data-theme=dark]{{color-scheme:dark}}
*{{box-sizing:border-box;min-width:0}}
body{{margin:0;background:var(--bg);color:var(--ink);font:16px/1.55 Inter,system-ui,sans-serif;overflow-x:clip}}
.band{{padding:clamp(28px,4vw,56px) max(5vw,16px)}}.wrap{{max-width:1240px;margin:0 auto}}
h1{{font:500 clamp(32px,5vw,52px)/1.05 Spectral,Georgia,serif;margin:0 0 16px;max-width:20ch}}
h2{{font:500 28px/1.15 Spectral,Georgia,serif;margin:0 0 8px}} h2 small{{font:15px Inter,sans-serif;color:var(--mute);margin-left:8px}}
p{{max-width:70ch}} .mute{{color:var(--mute)}}
.top{{border-bottom:1px solid var(--rule)}}
.hero{{display:grid;grid-template-columns:minmax(0,3fr) minmax(0,2fr);gap:40px;align-items:start}}
@media(max-width:820px){{.hero{{grid-template-columns:minmax(0,1fr)}}}}
.figs{{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:20px 44px;margin:0}}
.figs div b{{display:block;font:500 clamp(44px,6vw,64px)/1 Spectral,Georgia,serif;color:var(--acc)}}
.figs div b small{{font-size:.5em;color:var(--mute)}}
.figs div span{{font-size:14px;color:var(--mute)}}
.bar{{display:flex;height:10px;background:var(--rule);margin:10px 0 6px}}
.bar i{{display:block;height:100%}}.bar .m{{background:var(--acc)}}.bar .n{{background:var(--near)}}.bar .x{{background:var(--miss)}}.bar .c{{background:var(--mute)}}
.big .bar{{height:18px}}
ol.rules{{padding-left:1.2em;max-width:75ch}} ol.rules li{{margin:0 0 10px}}
.ainote{{max-width:62rem;margin:22px auto 0;padding:10px 14px;font-size:13.5px;color:var(--mute);border-left:3px solid var(--rule)}}
table.cost{{border-collapse:collapse;font-size:14px;font-variant-numeric:tabular-nums;margin:8px 0 14px}}table.cost tr.avg td{{font-weight:600;border-top:2px solid var(--ink)}}table.cost th,table.cost td{{padding:5px 14px 5px 0;border-bottom:1px solid var(--rule);text-align:left}}
.grid{{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%,280px),1fr));gap:16px;margin-top:18px}}
.card{{display:flex;flex-direction:column;gap:4px;padding:16px 18px;background:var(--pan);color:var(--ink);text-decoration:none;border:1px solid transparent}}
a.card:hover,a.card:focus-visible{{border-color:var(--acc);outline:none}}
.card .num{{font:500 22px/1 Spectral,Georgia,serif;color:var(--mute)}}
.card b{{font-weight:600;line-height:1.3}} .fam{{font-size:13px;color:var(--mute)}} .fam code{{font-size:12px;overflow-wrap:anywhere}}
.score{{font-size:15px;margin-top:6px}} .score strong{{color:var(--acc)}}
.why{{font-size:13px;color:var(--mute);margin:0}} .go{{font-size:14px;color:var(--acc);margin-top:auto;padding-top:6px}}
.todo{{opacity:.75}} .todo .score{{color:var(--mute)}}
.key{{font-size:13px;color:var(--mute)}} .key i{{display:inline-block;width:12px;height:12px;vertical-align:middle;margin:0 4px 0 12px}}
</style></head><body>
<header class="band top"><div class="wrap hero">
<div><p class="mute" style="margin:0 0 10px">eco replication series · {len(done)} of {len(reg)} papers done · <a href="https://github.com/ben-domingue/eco/issues/218">Feedback on the series or any replication: GitHub issue #218</a></p>
<h1>Published ecological analyses, refit from eco tables and checked number by number</h1>
<p>Each replication takes one table from the eco warehouse, refits the model the authors fit, and sets every estimate the paper prints beside the refit value. A row matches when the refit, rounded to the digits the paper prints, equals the published number. Every difference is given a cause; where we could not explain one, it is filed as <em>other</em> and the note says what was tried. One report per paper holds the full comparison and the script.</p></div>
<div class="big"><dl class="figs">
<div><b>{n_match}<small>/{n_rows}</small></b><span>published numbers matched exactly</span></div>
<div><b>{len(done)}</b><span>papers done, of {len(reg)} planned</span></div>
<div><b>{n_near}</b><span>near: within the published SE or 1%</span></div>
<div><b>{n_miss}</b><span>misses, each with a stated cause</span></div>
<div><b>{n_cod}</b><span>not comparable: covariate coded differently, likelihood matches</span></div></dl>
<div class="bar"><i class="m" style="width:{100*n_match/max(n_rows,1):.1f}%"></i><i class="n" style="width:{100*n_near/max(n_rows,1):.1f}%"></i><i class="x" style="width:{100*n_miss/max(n_rows,1):.1f}%"></i><i class="c" style="width:{100*n_cod/max(n_rows,1):.1f}%"></i></div>
<p class="key"><i style="background:var(--acc);margin-left:0"></i>match<i style="background:var(--near)"></i>near<i style="background:var(--miss)"></i>miss<i style="background:var(--mute)"></i>not comparable</p></div>
</div>
<p class="ainote"><b>How this was made.</b> Every replication was carried out by AI (Claude) following the written method below: #1 and #2 by the coordinating session itself, row by row; the rest by agents, whose main claims the coordinating session checked, re-deriving each data problem and each eco issue independently, without re-deriving every scored row. Treat individual rows as unreviewed until a person has checked them. This is a pilot, updated as papers finish. Scripts: <a href="https://github.com/ben-domingue/eco/tree/replications/replications">branch <code>replications</code></a>.</p></header>

<section class="band"><div class="wrap">
<h2>The rules</h2>
<ol class="rules">
<li><b>The data come from eco alone.</b> Every number that enters a fit or a scored row is read from the eco table at a pinned eco version with <code>eco_fetch()</code>. Authors' own data files, where deposited, are used only to check the eco table, never to fill it in.</li>
<li><b>The targets come from the paper alone.</b> Published values are typed from the paper's own tables and text (or its archived appendices), with page and table references. Not from package vignettes, textbooks about the paper, or memory.</li>
<li><b>Maximum likelihood only, for this pilot.</b> To keep each refit to minutes, the pilot covers analyses fit with likelihood software (unmarked, marked, RMark, secr). Bayesian analyses come later; the Kéry &amp; Royle crossbill (AHM2 ch. 4) waits for that round.</li>
<li><b>One verdict rule for every paper.</b> <em>Match</em>: equal at the printed precision. <em>Near</em>: within the published SE, or within 1% where none is printed. <em>Miss</em>: otherwise. Misses are reported, never dropped. A paper's verdict is "at least one row missed" if any row misses, so read it with its match share.</li>
<li><b>Coefficients on a different scale are not counted against eco.</b> When a coefficient differs only because the paper codes its covariate differently (or does not say how), it is marked <em>not comparable</em>, but only if that model's likelihood (AIC, deviance, log-likelihood) matches at the printed digits or within 0.1. We never rescale our estimate to claim a match.</li>
<li><b>Every difference gets a cause:</b> the eco build, an error in the paper, a choice the paper does not state, a software default, or a data subset. A cause on the eco side becomes an issue to fix in eco.</li>
<li><b>Two tiers.</b> Easy: well-documented results from textbook data or deposits with the authors' code. Hard: models to rebuild from the methods text, spatial masks, multistate or robust-design likelihoods.</li>
</ol>
<h2 style="margin-top:28px">What a replication costs</h2>{cost_html}
<h2 style="margin-top:28px">Open decisions</h2><ul>{dec_list}</ul>
<h2 style="margin-top:28px">Everything the series has surfaced</h2>
<h3>In eco: issues filed</h3><p class="mute">Each carries the <a href="https://github.com/ben-domingue/eco/issues?q=label%3A%22data+fix%22">data fix</a> label.</p><ul>{iss_list}</ul>
<h3>In the papers: errors the refit exposes</h3><ul>{paper_list}</ul>
<h3>In the software: defaults and versions that move published numbers</h3><ul>{soft_list}</ul>
<h2 style="margin-top:28px">What the differences so far trace to</h2>
<ul>{cause_list or "<li>None yet.</li>"}</ul>
</div></section>
{tier("easy", "Easy tier", "Textbook datasets and deposits that include the authors' code, with clearly reported estimates.")}
{tier("hard", "Hard tier", "Models rebuilt from the methods text, or needing spatial masks, program MARK, multistate or multi-scale likelihoods. Partial results are expected and the gaps are the point.")}
<script type="application/json" id="eco-replication-index">{json.dumps({"registry": reg, "results": res}, ensure_ascii=False).replace("</", "<\\/")}</script>
</body></html>
"""
(here / "index.html").write_text(page)
print(here / "index.html", len(done), n_match, n_rows)
