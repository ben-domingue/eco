"""Render the draft-2 method page: how replications are judged and shown (replications/plan_v2.html).

Reads the dipper and Arso Civil result_v2.json for the example figures, so the page stays in step
with the scorer. Usage: python3 replications/render_plan.py
"""
import html, json
from pathlib import Path

here = Path(__file__).parent
e = lambda s: html.escape(str(s), quote=True)
src = (here / "render.py").read_text()
css = src[src.index("<style>") + 7: src.index("</style>")].replace("{{", "{").replace("}}", "}")
css += """
.steps{counter-reset:s;list-style:none;padding:0;margin:0}
.steps>li{counter-increment:s;position:relative;padding:0 0 22px 52px;max-width:74ch}
.steps>li:before{content:counter(s);position:absolute;left:0;top:0;width:34px;height:34px;border-radius:50%;
  background:#1d3557;color:#fff;font:600 16px/34px Inter,system-ui,sans-serif;text-align:center}
.steps h3{margin:4px 0 6px;font-size:18px}
.vt{max-width:820px;width:100%}.vt td{white-space:normal;vertical-align:top}.vt td:first-child{white-space:nowrap;font-weight:600;width:1%}
.cards{display:grid;grid-template-columns:repeat(auto-fit,minmax(300px,1fr));gap:20px}
.card{background:#f3f3f5;border-radius:6px;padding:20px 22px}
.card h3{margin:0 0 4px}
.big{font:500 26px/1.15 Spectral,Georgia,serif;margin:6px 0 8px}
.prose p,.prose li{max-width:74ch}
.draft{background:#f3e7da;padding:12px 16px;border-radius:4px;font-size:14px;max-width:110ch}
"""

LINKS = {"lebreton_1992_dipper_cjs": "https://claude.ai/artifact/6BjaPF6JpPZRwdfLxewj7y",
         "arsocivil_2019_scotland_dolphin_rd": "https://claude.ai/artifact/3YAeUzG6hiacyHxe49EC8F"}
NAMES = {"lebreton_1992_dipper_cjs": "Lebreton et al. 1992: European dipper, Cormack-Jolly-Seber",
         "arsocivil_2019_scotland_dolphin_rd": "Arso Civil et al. 2019: bottlenose dolphins, robust design"}
COLOR = {"reproduced": "#1d3557", "conclusions reproduced": "#1d3557", "not reproduced": "#b3261e", "data differ": "#8a5a00"}


def card(t):
    r = json.loads((here / t / "result_v2.json").read_text())
    C = r["counts"]; v = r["paper_verdict"]; ch = r["checks"]
    ok = sum(c["agree"] for c in ch)
    causes = {}
    for x in r["rows"]:
        if x["v2"] == "miss" and x["group"] != "data":
            k = f'{x["cause"]["cause"].replace("_", " ")} ({x["cause"]["evidence"]})'
            causes[k] = causes.get(k, 0) + 1
    cs = "; ".join(f"{n} {k}" for k, n in causes.items()) or "none"
    return (f'<div class="card"><h3>{e(NAMES[t])}</h3>'
            f'<div class="big" style="color:{COLOR[v]}">{e(v.capitalize())}</div>'
            f'<p>{e(r["plan"].get("summary") or "")}</p>'
            f'<p><b>{ok} of {len(ch)}</b> conclusion checks agree. Of <b>{C["scored"]}</b> scored numbers: '
            f'{C["exact"]} exact, {C["last_digit"]} within the last printed digit, {C["derived"]} reproduced once the paper\'s '
            f'rounding is carried through, {C["miss"]} misses ({e(cs)}).</p>'
            f'<p>Data gate: <b>{e(r["gate"]["status"].replace("_", " "))}</b>.</p>'
            f'<p><a href="{LINKS[t]}">Open the page &rarr;</a></p></div>')


body = f"""
<header class="band"><div class="wrap">
<p class="mute"><a href="https://claude.ai/artifact/BMv5ndEDsanq3eCgibm3JM">&larr; eco replication series: all papers</a> &middot;
<a href="https://github.com/ben-domingue/eco/issues/218">Feedback: GitHub issue #218</a></p>
<p class="draft"><b>Draft for discussion.</b> A proposed change to how the series judges and presents a replication, tried on two papers.
The 17 pilot pages still use the old rule until this one is agreed.</p>
<h1>How a replication is judged and shown (draft 2)</h1>
<p class="lede" style="max-width:70ch">The pilot refit 17 published analyses from eco tables and scored every printed number as match, near (within one
standard error) or miss. That answered "how many numbers came back?" but not the question a reader has: do the paper's conclusions hold on
these data, and when they don't, is the problem in eco's data, in our refit or in the paper? Draft 2 is built around that question.</p>
</div></header>

<section class="band" style="padding-top:0"><div class="wrap prose">
<h2>What changes</h2>
<ul>
<li><b>Data problems are caught before any model is scored</b>, and the replication stops until the data are fixed.</li>
<li><b>Each paper has a named main analysis</b>, with a few checks of its conclusions, and the verdict rests on those.</li>
<li><b>Agreement is numerical, not statistical.</b> A number is reproduced if it agrees to the precision the paper printed. "Within one SE" is gone:
an SE measures sampling error, not whether two programs computed the same thing.</li>
<li><b>Every miss carries a cause and its evidence</b>, and misses sharing a cause are explained once.</li>
<li><b>One verdict per paper</b>, in words, at the top of the page.</li>
</ul>
<p>Unchanged: targets come only from the paper; every number that enters a fit comes from <code>eco_fetch()</code>;
authors' files are used only to check eco; fits are frequentist for now (MCMC comes later).</p>
</div></section>

<section class="band"><div class="wrap">
<h2>The steps</h2>
<ol class="steps">
<li><h3>Name the main analysis and its checks, before fitting</h3>
<p>A short file (<code>plan.json</code>) names the paper's main analysis, states its claims in a sentence each, assigns every printed
number to the main analysis, supporting results, method illustrations or data description, and lists 3-5 conclusion checks:
same best model, same ranking, same direction of an effect, same side of a significance or &Delta;AIC threshold.
For new replications this file is written and committed before any model is fit. For the two drafts here it was written after the first
round of results, and each page says so.</p></li>
<li><h3>Check the data (the data gate)</h3>
<p>Before scoring, the eco table is compared with the deposit it was built from, and both with what the paper says it analysed
(numbers of animals, sites, occasions, seasons).</p>
<table class="vt"><tbody>
<tr><td>eco differs from the deposit</td><td>Stop. It is an eco build error: file a "data fix" issue, repair the table, then replicate.</td></tr>
<tr><td>deposit differs from the paper, materially</td><td>Stop. The authors deposited different data from what they analysed; record it, and the paper's verdict is "data differ".</td></tr>
<tr><td>deposit differs from the paper, slightly</td><td>Go on, and show the difference on the page.</td></tr>
</tbody></table>
<p class="mute" style="font-size:14px">Material means any difference in a design quantity (sites, occasions, seasons, traps) or more than 1% of the analysed sample in a count.</p></li>
<li><h3>Fit</h3><p>As in the pilot.</p></li>
<li><h3>Score every number</h3>
<table class="vt"><tbody>
<tr><td>exact</td><td>equal at the paper's printed precision</td></tr>
<tr><td>last digit</td><td>within one unit of the last printed digit (likelihoods and AICs within 0.1). Counts (parameters, degrees of freedom, animals) must be exact.</td></tr>
<tr><td>derived</td><td>differs, but the paper's own printed inputs give the paper's number. Example: a p-value recomputed from the printed &chi;&sup2; and df; an AIC from the printed deviance and parameter count. Only counts if those inputs are themselves reproduced.</td></tr>
<tr><td>coding</td><td>a covariate coded differently with the likelihood unchanged (kept from the pilot)</td></tr>
<tr><td>miss</td><td>anything else. Each miss names a cause (eco data, data subset, software default, paper error, unstated choice) and whether the cause is <i>demonstrated</i> (shown by arithmetic or a refit) or only <i>proposed</i>.</td></tr>
</tbody></table></li>
<li><h3>Give one verdict</h3>
<table class="vt"><tbody>
<tr><td>Data differ</td><td>the data gate stopped</td></tr>
<tr><td>Reproduced</td><td>every conclusion check agrees, and every main-analysis number is reproduced or is a demonstrated error in the paper</td></tr>
<tr><td>Conclusions reproduced</td><td>every conclusion check agrees, but some main-analysis numbers miss</td></tr>
<tr><td>Not reproduced</td><td>a conclusion check disagrees</td></tr>
</tbody></table></li>
</ol>
</div></section>

<section class="band"><div class="wrap">
<h2>Two papers under the new rule</h2>
<p style="max-width:74ch">The dipper is the easy case: a methods classic whose eco table is the textbook copy of the data. Arso Civil is the stress test:
a custom likelihood, a model family where the authors' software can stop early, and a conclusion that changes.</p>
<div class="cards">{card("lebreton_1992_dipper_cjs")}{card("arsocivil_2019_scotland_dolphin_rd")}</div>
</div></section>

<section class="band"><div class="wrap prose">
<h2>What the stress test changed</h2>
<p>Running Arso Civil through the format exposed five gaps, now fixed in the scorer and renderer:</p>
<ul>
<li><b>Counts must be exact.</b> A parameter count of 190 against 191 had passed as "within the last digit".</li>
<li><b>Subgroup counts are judged against the whole sample.</b> 42 males against the paper's 43 is one animal of 205, not 2% of the males, so it does not stop the replication.</li>
<li><b>An optimizer panel.</b> When the refit reaches a higher likelihood than the paper reports under the same model, the page shows it model by model, because then the "miss" is the paper's number, not ours.</li>
<li><b>One explanation per cause.</b> 57 misses reduce to five causes, each stated once with the rows it covers.</li>
<li><b>A threshold check on differences</b> ("the trend model is ahead by more than 2 QAICc"), for claims that rest on a gap between models.</li>
</ul>
</div></section>

<section class="band"><div class="wrap prose">
<h2>Open questions</h2>
<p>Comments on <a href="https://github.com/ben-domingue/eco/issues/218">issue #218</a>.</p>
<ol>
<li><b>Is "not reproduced" the right word for Arso Civil?</b> The survival estimates come back, and the refit finds higher likelihoods than the paper with the same model; the paper's model selection is what fails. A reader may take "not reproduced" to mean our refit failed. Alternatives: a separate verdict such as "conclusion changes on refit", or keep the four verdicts and rely on the one-sentence summary.</li>
<li><b>Should a demonstrated paper error that touches a claim still allow "reproduced"?</b> For the dipper the errors are typos in two intervals; elsewhere one might sit in the central result.</li>
<li><b>The "derived" rule is still narrow.</b> It covers p from &chi;&sup2;, AIC from deviance and symmetric intervals; AICc, QAIC, &Delta;AIC, weights and log-normal intervals come next, added only when a paper needs them.</li>
<li><b>Who writes the plan file, and who checks it?</b> In the pilot, the agent that refits also names the main analysis and the checks. A second reader, human or a separate agent, could sign it off before fitting.</li>
</ol>
</div></section>

<section class="band"><div class="wrap prose">
<h2>Next</h2>
<ol>
<li>Agree the rule on these two pages.</li>
<li>Rerun the papers whose eco tables are being repaired (Moinet, Chandler, Hamm, mallard, willow tit, Leith) once the fixes ship, through the gate.</li>
<li>Apply the format to the remaining pilot papers, then to new ones, with the plan file written first.</li>
<li>Write a machine-readable index of all replications.</li>
</ol>
<p class="ainote">Written by the coordinating Claude session (an AI) on 2026-12-19. Code: <code>score_v2.py</code>, <code>render_v2.py</code>, <code>data_gate.R</code>
on <a href="https://github.com/ben-domingue/eco/tree/replications/replications">branch replications</a>.</p>
</div></section>
"""

out = f"""<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Replication series: how results are judged (draft 2)</title>
<style>{css}</style></head><body>{body}</body></html>"""
(here / "plan_v2.html").write_text(out)
print("wrote", here / "plan_v2.html")
