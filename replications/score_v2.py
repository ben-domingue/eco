#!/usr/bin/env python3
"""Second-draft scoring (December 2026 revision, after the feedback on #218).

Reads <table>/result.json (the fitted values; nothing is refit), <table>/plan.json (the analysis
plan: main analysis, row groups, conclusion checks, causes of misses) and <table>/gate.json (the
data gate), and writes <table>/result_v2.json.

Verdict per number (replaces match / near / miss):
  exact        equal at the digits the paper prints
  last_digit   within one unit of the last printed digit (rounding); likelihood, deviance and AIC
               rows within max(one unit, 0.1) (optimizer convergence)
  derived      the paper computed it from other printed, rounded numbers: its own formula applied to
               its printed inputs gives the printed value, and our values of those inputs are
               reproduced. Formulas: p from chi-square and df; AIC = deviance + 2 x parameters;
               symmetric interval = estimate -+ 1.96 SE
  coding       kept from the pilot rule (covariate coded differently, likelihood matches)
  miss         anything else; each miss carries a cause from plan.json
The 1-SE "near" verdict is retired: statistical error is not a measure of numerical agreement.

Rows in the "data" group are the data check, not scored. Paper verdict:
  data differ             the data gate stopped
  reproduced              every main-analysis number reproduced (or a demonstrated paper error)
                          and every conclusion check agrees
  conclusions reproduced  every conclusion check agrees, but some main-analysis number misses
  not reproduced          a conclusion check disagrees
Usage: python3 replications/score_v2.py <table>
"""
import json, math, re, sys
from pathlib import Path
from scipy.stats import chi2

here = Path(__file__).resolve().parent
table = sys.argv[1]
d = here / table
r = json.loads((d / "result.json").read_text())
plan = json.loads((d / "plan.json").read_text())
gate = json.loads((d / "gate.json").read_text()) if (d / "gate.json").exists() else None
rows = r["rows"]
LIK = re.compile(r"^(aic|aicc|qaic|qaicc|dev|deviance|loglik|neg2ll)$", re.I)
REPRO = {"exact", "last_digit", "derived"}

def rnd(x, dig): return round(x + 0.0, dig)
def same_at(x, pub, dig): return abs(rnd(x, dig) - pub) < 0.5 * 10 ** -dig
key = lambda x: (x["model"], x["param"])
by = {key(x): x for x in rows}

def group_of(x):
    for g in plan["groups"]:
        if "model" in g and x["model"] in g["model"]: return g["group"]
        if "source_prefix" in g and any(x["source"].startswith(p) for p in g["source_prefix"]): return g["group"]
    return "supporting"

def otype(x):
    p = x["param"]
    if re.match(r"^(R|m|never|X|U)_", p): return "data summary"
    if LIK.match(p) or p == "np": return "likelihood and AIC"
    if re.match(r"^(lrt|gof|test3sr)_", p): return "tests"
    if p.endswith("_se") or re.search(r"_(lcl|ucl)$", p): return "SEs and intervals"
    return "estimates"

# counts (parameters, degrees of freedom, numbers of animals or cells) are integers: no rounding
# tolerance applies to them, only exact agreement
COUNT = lambda x: x["param"] in ("np", "K") or x["param"].endswith("_df") or otype(x) == "data summary" \
    or (x["digits"] == 0 and float(x["published"]).is_integer() and x["param"].startswith(("n_", "males", "females", "unknown")))
# pass 1: exact, last digit, coding
for x in rows:
    x["group"], x["otype"] = group_of(x), otype(x)
    u = 10 ** -(x["digits"] or 0)
    tol = max(u, 0.1) if LIK.match(x["param"]) else u
    if x["verdict"] == "coding": v = "coding"
    elif x["ours"] is not None and same_at(x["ours"], x["published"], x["digits"]): v = "exact"
    elif x["ours"] is not None and not COUNT(x) and abs(x["ours"] - x["published"]) <= tol + 1e-12: v = "last_digit"
    else: v = "miss"
    x["v2"], x["how"] = v, ""

# pass 2: derived from printed inputs (repeat until stable: an input may itself be derived)
def ok(m, p): y = by.get((m, p)); return y is not None and y["v2"] in REPRO
changed = True
while changed:
    changed = False
    for x in rows:
        if x["v2"] != "miss": continue
        m, p, dig = x["model"], x["param"], x["digits"]
        cand = None
        if p.endswith("_p"):
            s, df = by.get((m, p[:-2] + "_chi2")), by.get((m, p[:-2] + "_df"))
            if s and df and ok(m, s["param"]) and ok(m, df["param"]):
                cand = (chi2.sf(s["published"], df["published"]),
                        f"p from the printed chi-square {s['published']} on {df['published']:g} df")
        elif p.lower() == "aic":
            dv, npar = by.get((m, "dev")), by.get((m, "np"))
            if dv and npar and ok(m, "dev") and ok(m, "np"):
                cand = (dv["published"] + 2 * npar["published"],
                        f"printed deviance {dv['published']} + 2 x printed parameters {npar['published']:g}")
        else:
            mm = re.match(r"^(.*)_sym_(lcl|ucl)$", p)
            if mm:
                est, se = by.get((m, mm.group(1))), by.get((m, mm.group(1) + "_se"))
                if est and se and ok(m, est["param"]) and ok(m, se["param"]):
                    sgn = -1 if mm.group(2) == "lcl" else 1
                    cand = (est["published"] + sgn * 1.96 * se["published"],
                            f"printed estimate {est['published']} {'-' if sgn < 0 else '+'} 1.96 x printed SE {se['published']}")
        if cand and same_at(cand[0], x["published"], dig):
            x["v2"], x["how"] = "derived", f"{cand[1]} gives {cand[0]:.{dig + 2}f}, printed {x['published']}"
            changed = True

# causes of the remaining misses
def mnum(m): return m.split(":")[0].strip()
def selects(c, x):
    if any(x["model"] == m and x["param"] == p for m, p in c.get("rows", [])): return True
    sel = c.get("select")
    if not sel: return False
    if "models" in sel and mnum(x["model"]) not in [str(v) for v in sel["models"]]: return False
    if "params" in sel and x["param"] not in sel["params"]: return False
    return True
for x in rows:
    if x["v2"] == "miss" and x["group"] != "data":
        c = next((c for c in plan.get("miss_causes", []) if selects(c, x)), None)
        x["cause"] = {k: c[k] for k in ("cause", "evidence", "note")} if c else {"cause": "unexplained", "evidence": "none", "note": ""}

# conclusion checks (ours against the paper's printed values); numbered models ("1: S(trend) ...")
# are shown by number in the details
def short(m): return ("model " + m.split(":")[0]) if re.match(r"^\d+:", m) else m
def val(m, p, which): return by[(m, p)][which]
checks = []
for c in plan.get("checks", []):
    if c["type"] in ("rank", "top"):
        pub = sorted(c["models"], key=lambda m: val(m, c["param"], "published"))
        our = sorted(c["models"], key=lambda m: val(m, c["param"], "ours"))
        agree = pub == our if c["type"] == "rank" else pub[0] == our[0]
        det = (f"paper: {' < '.join(map(short, pub))}; refit: {' < '.join(map(short, our))}" if c["type"] == "rank"
               else f"paper: {short(pub[0])}; refit: {short(our[0])}")
    elif c["type"] == "order":
        f = (lambda a, b: a < b) if c["rel"] == "<" else (lambda a, b: a > b)
        pa, pb = val(*c["a"], "published"), val(*c["b"], "published")
        oa, ob = val(*c["a"], "ours"), val(*c["b"], "ours")
        agree = f(pa, pb) == f(oa, ob)
        det = f"paper: {pa} {c['rel']} {pb}; refit: {oa:.3f} {c['rel']} {ob:.3f}"
    elif c["type"] == "threshold":
        p0, o0 = val(*c["row"], "published"), val(*c["row"], "ours")
        agree = (p0 < c["lt"]) == (o0 < c["lt"])
        det = f"paper: {p0}; refit: {o0:.4f}"
    elif c["type"] == "gap":
        # (b - a) > t on the paper's values and on ours
        pg = val(*c["b"], "published") - val(*c["a"], "published")
        og = val(*c["b"], "ours") - val(*c["a"], "ours")
        agree = (pg > c["gt"]) == (og > c["gt"])
        det = f"paper: {pg:.2f}; refit: {og:.2f} (claim holds if above {c['gt']:g})"
    checks.append({"label": c["label"], "agree": bool(agree), "detail": det})

# optimizer: is our likelihood higher than the paper's for the same model?
optimum = []
op = plan.get("optimum")
if op:
    for m in op["models"]:
        x = by[(m, op["param"])]
        u = 10 ** -(x["digits"] or 0)
        diff = x["ours"] - x["published"]   # lower is better (deviance-type)
        state = "higher likelihood" if diff < -u else ("same" if abs(diff) <= u else "lower likelihood")
        optimum.append({"model": m, "published": x["published"], "ours": x["ours"], "state": state})
        if state == "higher likelihood": x["better_optimum"] = True

# paper verdict
main = [x for x in rows if x["group"] == "main"]
main_ok = all(x["v2"] in REPRO or (x["v2"] == "miss" and x["cause"]["cause"] == "paper_error"
                                   and x["cause"]["evidence"] == "demonstrated") for x in main)
if gate and gate.get("stop"): verdict = "data differ"
elif not all(c["agree"] for c in checks): verdict = "not reproduced"
elif main_ok: verdict = "reproduced"
else: verdict = "conclusions reproduced"

scored = [x for x in rows if x["group"] != "data"]
count = lambda xs, v: sum(1 for x in xs if x["v2"] == v)
groups = [g for g in ["main", "supporting", "illustration"] if any(x["group"] == g for x in rows)]
types = sorted({x["otype"] for x in scored})
table_gt = {g: {t: {"n": sum(1 for x in scored if x["group"] == g and x["otype"] == t),
                    "repro": sum(1 for x in scored if x["group"] == g and x["otype"] == t and x["v2"] in REPRO)}
                for t in types} for g in groups}
out = dict(r)
out.update(rows=rows, plan=plan, gate=gate, checks=checks, optimum=optimum, paper_verdict=verdict, scoring="v2",
           counts={"scored": len(scored), "exact": count(scored, "exact"), "last_digit": count(scored, "last_digit"),
                   "derived": count(scored, "derived"), "miss": count(scored, "miss"), "coding": count(scored, "coding"),
                   "data_rows": len(rows) - len(scored),
                   "data_rows_equal": sum(1 for x in rows if x["group"] == "data" and x["v2"] == "exact")},
           by_group_type=table_gt)
(d / "result_v2.json").write_text(json.dumps(out, indent=1, ensure_ascii=False))
print(verdict, out["counts"])
for c in checks: print(" ", "agree" if c["agree"] else "DISAGREE", c["label"], "|", c["detail"])
for x in rows:
    if x["v2"] == "miss" and x["group"] != "data": print("  miss", x["model"], x["param"], x["cause"]["cause"])
