#!/usr/bin/env python3
"""Rank open queue rows by how thin their corpus cell is.

For every `available` or `needs-look` row of queue/candidates.csv, guess the
taxon group, response type, realm and whether it is outside the USA from the
row's own text (keyword rules on the title and data type, then the notes, so a guess: `basis` shows the words that fired),
count the tables the corpus already has in that taxon_group x response_type
cell (metadata/tags.csv, BBS partitions counted once), and score

    scarcity = 1 / (1 + tables in the cell) + 0.1 if not USA + 0.1 if Marine

Advisory only (PRIORITIES.md, "Which deposit to build next"): it ranks, it does
not filter. Writes queue/scarcity.csv, highest first.

Usage: python3 tools/queue_scarcity.py
"""
import csv, os, re, collections

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TAXA = [  # first match wins
    ("Reptiles", r"reptil|snake|lizard|turtle|tortoise|gecko|skink|crocod|caiman|alligator|terrapin|viper|python|monitor\b|herpet(?!ofauna)"),
    ("Amphibians", r"amphib|frog|toad|salamander|newt|anuran|tadpole|hellbender|herpetofauna"),
    ("Fish", r"\bfish|trout|salmon|shark|\bray\b|\beel\b|goby|darter|sculpin|lamprey|sturgeon|minnow|bass\b|electrofish|gillnet|seine|bruv|char\b|charr|cod\b"),
    ("Invertebrates", r"invertebr|insect|butterfl|moth|\bbee\b|bees|bumble|beetle|dragonfl|damselfl|spider|crayfish|crab|mussel|snail|mosquito|\bant\b|ants\b|coral|urchin|lobster|shrimp|zooplankton|macroinvert|arthropod|pollinator|tick\b|ticks|limpet|abalone|grasshopper"),
    ("Birds", r"\bbird|avian|owl|warbler|sparrow|duck|goose|geese|waterfowl|seabird|penguin|raptor|eagle|hawk|grouse|shorebird|songbird|passerine|point count|woodpecker|parrot|rail\b|heron|tern\b|gull|albatross|petrel|plover|crane|vulture|swift|thrush|quail|pheasant|bbs\b"),
    ("Mammals", r"mammal|bear|wolf|wolves|coyote|fox|deer|elk|moose|carniv|felid|\bcat\b|cats\b|lynx|bobcat|leopard|tiger|jaguar|puma|cougar|lion|bat\b|bats\b|rodent|mouse|mice|vole|squirrel|marten|fisher|otter|mink|badger|whale|dolphin|porpoise|seal\b|seals|primate|monkey|lemur|elephant|ungulate|hare|rabbit|camera.?trap|boar|pig\b|possum|kangaroo|wallaby|marsupial|shrew|beaver|weasel|stoat|raccoon|skunk|caribou|bison|antelope|sloth|pangolin|civet|hyena|dog\b|dingo|cetacean|manatee|dugong|sirenian"),
    ("Plants", r"\bplants?\b|orchid|seedling|flora\b|macrophyte|seagrass|kelp|alga|lichen|bryoph|moss\b|vascular"),
]
RESP = [
    ("state", r"multi-?state|multistate|breeding state|multi-?event"),
    ("ordinal", r"ordinal|calling index|abundance class|cover class"),
    ("multinomial_cell", r"removal|double.?observer|distance.?sampl|distance bin|time.?of.?detection|time.?removal|depletion|multinomial"),
    ("binomial_count", r"binomial|out of \d+ (sub)?plots|frequency in"),
    ("count", r"\bcount|n-?mixture|abundance|transect|point.?count|quadrat|census|trap catch|per trap|density"),
    ("detection", r"occupan|detection|presence|absence|capture|recapture|cjs|scr\b|secr|mark|resight|encounter|camera|edna|acoustic|aru\b|history|histories"),
]
MARINE = r"marine|ocean|reef|coastal|sea\b|seabird|intertidal|kelp|whale|dolphin|porpoise|shark|pelagic|estuar|offshore|seagrass|coral|cetacean|bruv|penguin"
FRESH = r"stream|river|lake|pond|wetland|freshwater|electrofish|amphib|frog|salamander|trout|crayfish|macroinvert|riparian"
USA = (r"\busa?\b|united states|u\.s\.|usgs|sciencebase|neon\b|alaska|alabama|arizona|arkansas|california|colorado|connecticut|delaware|florida|georgia(?! \(country)|"
       r"hawai|idaho|illinois|indiana|iowa|kansas|kentucky|louisiana|maine|maryland|massachusetts|michigan|minnesota|mississippi|missouri|montana|nebraska|nevada|"
       r"new hampshire|new jersey|new mexico|new york|north carolina|north dakota|ohio|oklahoma|oregon|pennsylvania|rhode island|south carolina|south dakota|tennessee|"
       r"texas|utah|vermont|virginia|washington|wisconsin|wyoming|appalachian|yellowstone|great basin|sierra nevada|chesapeake|everglades|puerto rico")

def first(rules, text):
    for name, rx in rules:
        m = re.search(rx, text, re.I)
        if m: return name, m.group(0)
    return "", ""

def main():
    tags = [r for r in csv.DictReader(open(os.path.join(ROOT, "metadata", "tags.csv"), newline="", encoding="utf-8"))]
    cell = collections.Counter(); seen_bbs = set()
    for r in tags:
        if re.match(r"ziolkowski_2026_bbs_", r["table"]):
            k = (r["taxon_group"], r["response_type"])
            if k in seen_bbs: continue
            seen_bbs.add(k)
        cell[(r["taxon_group"], r["response_type"])] += 1
    out = []
    for r in csv.DictReader(open(os.path.join(ROOT, "queue", "candidates.csv"), newline="", encoding="utf-8")):
        st = (r["status"] or "").strip()
        if not re.match(r"(available|needs-look)", st): continue
        text = " ".join([r["candidate"], r["data_type"], r["notes"]])
        tg, tw = first(TAXA, r["candidate"] + " " + r["data_type"])
        if not tg: tg, tw = first(TAXA, r["notes"])
        rt, rw = first(RESP, r["data_type"] + " " + r["candidate"])
        if not rt: rt, rw = first(RESP, text)
        realm = "Marine" if re.search(MARINE, text, re.I) else "Freshwater" if re.search(FRESH, text, re.I) else "Terrestrial"
        usa = bool(re.search(USA, text, re.I)) or r["source"].lower() in ("sciencebase", "neon", "usgs")
        n = cell.get((tg, rt), 0) if tg and rt else ""
        score = (1 / (1 + n) if n != "" else 0) + (0 if usa else 0.1) + (0.1 if realm == "Marine" else 0)
        out.append({"candidate": r["candidate"][:140], "doi_or_url": r["doi_or_url"], "status": st.split(":")[0],
                    "license": r["license"], "difficulty": r["difficulty_1to5"], "taxon_group": tg, "response_type": rt,
                    "realm": realm, "usa": "yes" if usa else "no/unknown", "corpus_tables_in_cell": n,
                    "scarcity": f"{score:.3f}", "basis": f"{tw} | {rw}"})
    out.sort(key=lambda x: (-float(x["scarcity"]), x["candidate"]))
    with open(os.path.join(ROOT, "queue", "scarcity.csv"), "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(out[0].keys())); w.writeheader(); w.writerows(out)
    print(f"{len(out)} open rows -> queue/scarcity.csv")
    print("corpus cells:", sorted(((k, v) for k, v in cell.items()), key=lambda kv: kv[1])[:12])

if __name__ == "__main__":
    main()
