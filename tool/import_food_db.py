#!/usr/bin/env python3
"""Build the bundled Indian food library (assets/food_db/foods.json).

Run once from the project root after downloading the Kaggle datasets to
/media/shawn/DATA/dev/cache/kaggle (see the README in that folder):

    python3 tool/import_food_db.py

Sources (personal use; see the app's About & credits screen):
  * IFCT 2017 — Indian Food Composition Tables, National Institute of
    Nutrition (via kaggle gijoe707/ifct2017; licence: unknown). Raw
    ingredients, per 100 g. Energy is in kJ → converted to kcal.
  * INDB 2025 — Anuvaad Indian Nutrient Databank dishes (via kaggle
    batthulavinay/indian-food-nutrition; CC-BY-SA-4.0). Cooked dishes, per
    100 g. Filtered: see FILTERS below.
  * Kerala estimates — kaggle shadab80k/indian-food-nutrition-and-calories-
    dataset (CC-BY-SA-4.0). Round-number estimates; used ONLY for Kerala dishes
    missing from both sources above, and labelled "estimate" in the app.
  * Kerala dish names — kaggle reshureshm/kerala-food-items (CC0). Used only
    for English descriptions as search aliases.

Every food is per 100 g. Serving sizes (1 idli, 1 cup sambar …) and Kerala
spelling variants are applied by the app at runtime. Writes tool/food_import_report.md listing everything dropped or
flagged, and why.
"""

import csv
import json
import re
from pathlib import Path

CACHE = Path("/media/shawn/DATA/dev/cache/kaggle")
ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "food_db" / "foods.json"
REPORT = ROOT / "tool" / "food_import_report.md"

KJ_PER_KCAL = 4.184

# ── Filters for the INDB dishes ───────────────────────────────────────────
# INDB recipes count ALL frying/cooking oil as eaten, so many dishes come out
# with impossible fat (poori 78 g/100 g). Drop anything over 40 g fat per
# 100 g unless it genuinely is mostly fat.
MAX_FAT_G = 40
GENUINELY_FATTY = re.compile(
    r"mayonnaise|dressing|tartare sauce|baghar|tadka", re.I)
# Energy must agree with the macros (4/4/9 kcal per g) within 20%.
MAX_ENERGY_MISMATCH = 0.20
# Known-wrong rows (checked by hand against standard values).
KNOWN_BAD = {
    "Boiled egg (Ubla anda)": "45 kcal & 4.4 g protein per 100 g; a boiled "
                              "egg is ~155 kcal & 13 g",
    "Rice puttu (Ari puttu)": "82 kcal & 12 g carbs per 100 g; puttu is "
                              "~170–200 kcal",
    "Appam": "22.6 g fat per 100 g; appam is low-fat (~180 kcal, ~4 g fat)",
    "Plain dosa": "381 kcal per 100 g (dry-batter basis); a cooked plain "
                  "dosa is ~180–200 kcal per 100 g",
}

# Everyday foods missing from every dataset, or dropped above because the
# dataset value was wrong (mostly fried foods with all frying oil counted).
# Typical values per 100 g, hand-entered and labelled "estimate" in the app.
HAND_ESTIMATES = [
    # Kerala staples not in any dataset
    ("Kerala Parotta", 330, 7, 45, 13, ["Porotta", "Barotta"]),
    ("Idiyappam", 150, 2.5, 33, 0.5, ["String hoppers", "Noolappam"]),
    ("Tapioca, raw", 160, 1.4, 38, 0.3, ["Kappa, raw", "Cassava, raw"]),
    ("Kappa (boiled tapioca)", 125, 1.0, 30, 0.2, ["Kappa", "Kappa puzhukku",
                                                  "Cassava, boiled"]),
    ("Unniyappam", 290, 4, 50, 8, ["Unni appam"]),
    ("Pazham pori (banana fritter)", 270, 3, 40, 11,
     ["Ethakka appam", "Banana bajji"]),
    ("Banana chips (Kerala)", 520, 2.3, 58, 33,
     ["Ethakka upperi", "Kaya varuthathu", "Banana chips"]),
    # Standard reference value (the dataset's boiled egg was wrong)
    ("Egg, hard-boiled", 155, 12.6, 1.1, 10.6, ["Boiled egg", "Egg boiled"]),
    # Fried foods dropped for oil-inflated values
    ("Poori", 300, 6.5, 40, 13, ["Puri"]),
    ("Bhatura", 320, 7.5, 45, 12, []),
    ("Medu vada (urad dal vada)", 290, 10, 30, 15,
     ["Vada", "Uzhunnu vada", "Ulundu vadai"]),
    ("Parippu vada (dal vada)", 310, 12, 30, 16,
     ["Masala vada", "Paruppu vadai"]),
    ("Onion pakoda", 300, 7, 30, 17, ["Onion pakora", "Ulli vada"]),
    ("Potato bonda", 250, 5, 32, 11, ["Aloo bonda"]),
    ("Vegetable cutlet", 220, 5, 25, 11, []),
    ("Fish cutlet", 230, 13, 18, 12, ["Meen cutlet"]),
    ("Kachori", 400, 8, 45, 21, []),
    ("Gulab jamun", 330, 5, 50, 12, []),
    ("Dahi vada", 180, 6, 20, 8, ["Dahi bhalla"]),
    # Eating out: Arabic-Kerala and Indo-Chinese restaurant food. Typical
    # restaurant values (portions and oil vary a lot — edit if you know
    # better).
    ("Chicken shawarma (roll)", 205, 11, 20, 9,
     ["Shawarma roll", "Shawarma"]),
    ("Chicken shawarma (plate)", 193, 10, 17, 9.5, ["Shawarma plate"]),
    ("Alfaham (grilled chicken)", 195, 22, 2, 11,
     ["Al faham", "Alfahm", "Arabic grilled chicken"]),
    ("Chicken mandi", 165, 9, 20, 5.5, ["Kuzhimandi", "Mandi"]),
    ("Mutton mandi", 180, 9, 19, 7.5, ["Mutton kuzhimandi"]),
    ("Kuboos", 270, 9, 55, 1.5, ["Khubz", "Arabic bread", "Pita bread"]),
    ("Broasted chicken", 250, 20, 9, 15,
     ["Fried chicken", "Crispy fried chicken"]),
    ("Garlic sauce (toum)", 596, 1, 4, 64, ["Toum", "Shawarma sauce"]),
    ("Kerala beef fry", 252, 22, 5, 16,
     ["Beef ularthiyathu", "Beef roast (Kerala)"]),
    ("Kerala beef curry", 183, 16, 5, 11, ["Beef curry"]),
    ("Kothu parotta", 231, 8, 25, 11, ["Kothu porotta", "Kothu paratha"]),
    ("Chicken fried rice", 190, 8, 25, 6.5, []),
    ("Egg fried rice", 178, 6, 25, 6, []),
    ("Chicken noodles", 183, 8, 22, 7, ["Chicken hakka noodles",
                                        "Chicken chowmein"]),
    ("Chicken momos (steamed)", 187, 9, 22, 7, ["Momo", "Momos"]),
    ("Chicken burger", 251, 13, 25, 11, ["Burger"]),
]

# IFCT rows left out, with the reason (shown in the report).
IFCT_EXCLUDE = {
    "F015": "Tapioca: IFCT 2017 lists the raw root at 334 kJ (80 kcal) per "
            "100 g with 75% moisture — far wetter than typical tapioca "
            "(~60%, ~160 kcal). Replaced by 'Tapioca, raw' (160 kcal) and "
            "'Kappa (boiled tapioca)' (125 kcal) estimates.",
}

# Words that mark a food as Kerala/South Indian (for picking estimates).
KERALA_WORDS = ["parotta", "puttu", "idiyappam", "appam", "kappa", "tapioca",
                "sambar", "avial", "thoran", "erissery", "olan", "idli",
                "dosa", "payasam", "meen", "rasam", "unniyappam", "pathiri",
                "moru", "kootu", "ada"]

# Spelling variants and serving sizes are handled IN THE APP
# (lib/features/nutrition/domain/food_search.dart / servings.dart), so they
# apply to every food — built-in and custom too — without changing any row.


def norm(s):
    return re.sub(r"\s+", " ", re.sub(r"[^a-z0-9 ]", " ", s.lower())).strip()


def keys(name, aliases=()):
    """Names a food answers to, for de-duplication: the full name, the name
    without its bracketed part, and every alias."""
    out = {norm(name), norm(re.sub(r"\([^)]*\)", " ", name))}
    out.update(norm(a) for a in aliases)
    return {k for k in out if k}


def aliases_for(name, extra=()):
    """Alternative names given in brackets, e.g. "Boiled rice (Uble chawal)"
    → "Uble chawal" — skipping fragments like "with semolina"."""
    out = []
    for inner in re.findall(r"\(([^)]*)\)", name):
        for part in re.split(r"[/,]", inner):
            part = part.strip()
            if len(part) > 3 and not re.match(r"(with|without|and|or)\b",
                                              part, re.I):
                out.append(part)
    out += list(extra)
    seen, result = {norm(name)}, []
    for a in out:
        n = norm(a)
        if n and n not in seen:
            seen.add(n)
            result.append(a)
    return result


def entry(name, kcal, p, c, f, source, extra_aliases=()):
    aliases = aliases_for(name, extra_aliases)
    return {
        "n": name.strip(),
        "a": aliases,
        "k": round(kcal, 1),
        "p": round(p, 1),
        "c": round(c, 1),
        "f": round(f, 1),
        "s": source,
    }


def num(x):
    try:
        return float(x)
    except (TypeError, ValueError):
        return None


def main():
    report = []
    foods = []

    # Kerala recipe list → English descriptions as aliases (CC0).
    kerala_desc = {}
    for r in csv.DictReader(open(CACHE / "reshureshm_kerala-food-items" /
                                 "kerala_items.csv", encoding="utf-8",
                                 errors="replace")):
        m = re.match(r"(?:kerala\s+)?([^()]+?)\s*\(([^)]*)\)",
                     r["RecipeName"].strip(), re.I)
        if m:
            kerala_desc[norm(m.group(1))] = m.group(2).strip()

    # IFCT 2017 — raw ingredients.
    ifct_n = 0
    for r in csv.DictReader(open(CACHE / "gijoe707_ifct2017" /
                                 "ifct2017_compositions.csv",
                                 encoding="utf-8-sig")):
        if r["code"] in IFCT_EXCLUDE:
            report.append(f"IFCT left out: {IFCT_EXCLUDE[r['code']]}")
            continue
        kj, p, c, f = (num(r["enerc"]), num(r["protcnt"]),
                       num(r["choavldf"]), num(r["fatce"]))
        if kj == 0:
            # IFCT doesn't give energy/fat for pure fats and oils (they're
            # listed as 0). Use the standard reference value instead.
            fat = 99.8 if re.search(r"ghee", r["name"], re.I) else 100.0
            if re.search(r"oil|ghee|vanaspati", r["name"], re.I):
                foods.append(entry(r["name"], fat * 9 - (8 if fat < 100 else 16),
                                   0, 0, fat, "estimate"))
                report.append(f"IFCT {r['name']}: listed as 0 kcal (not "
                              "analysed) → standard value used, labelled "
                              "estimate")
            else:
                report.append(f"IFCT skipped (0 kcal): {r['name']}")
            continue
        if None in (kj, p, c, f):
            report.append(f"IFCT skipped (missing value): {r['name']}")
            continue
        foods.append(entry(r["name"], kj / KJ_PER_KCAL, p, c, f, "ifct2017"))
        ifct_n += 1

    # INDB 2025 — dishes, filtered.
    indb_n = dropped_fat = dropped_energy = dropped_bad = 0
    for r in csv.DictReader(open(CACHE / "batthulavinay_indian-food-nutrition"
                                 / "Indian_Food_Nutrition_Processed.csv",
                                 encoding="utf-8")):
        name = r["Dish Name"].strip()
        k, c, p, f = (num(r["Calories (kcal)"]), num(r["Carbohydrates (g)"]),
                      num(r["Protein (g)"]), num(r["Fats (g)"]))
        if name in KNOWN_BAD:
            report.append(f"INDB dropped (known wrong): {name} — "
                          f"{KNOWN_BAD[name]}")
            dropped_bad += 1
            continue
        if f > MAX_FAT_G and not GENUINELY_FATTY.search(name):
            report.append(f"INDB dropped (fat {f:g} g/100 g, frying oil "
                          f"counted as eaten): {name}")
            dropped_fat += 1
            continue
        est = 4 * c + 4 * p + 9 * f
        if k > 20 and abs(k - est) / k > MAX_ENERGY_MISMATCH:
            report.append(f"INDB dropped (energy {k:g} kcal vs {est:.0f} "
                          f"from macros): {name}")
            dropped_energy += 1
            continue
        extra = [kerala_desc[w] for w in kerala_desc if
                 re.search(rf"\b{re.escape(w)}\b", norm(name))]
        foods.append(entry(name, k, p, c, f, "indb2025", extra))
        indb_n += 1

    # Kerala estimates — only dishes missing from both sources.
    have = set()
    for fd in foods:
        have |= keys(fd["n"], fd["a"])
    est_n = 0
    # Hand-entered estimates first: they're deliberate and beat the Kaggle
    # estimates for the same dish.
    for name, k, p, c, f, al in HAND_ESTIMATES:
        if norm(name) in have:
            continue
        e = entry(name, k, p, c, f, "estimate", al)
        foods.append(e)
        have |= keys(e["n"], e["a"])
        est_n += 1
    for r in csv.DictReader(open(
            CACHE / "shadab80k_indian-food-nutrition-and-calories-dataset" /
            "indian_food_nutrition_calories - Sheet1.csv", encoding="utf-8")):
        name = r["Food_Item"].strip()
        if not re.search(r"kerala|south", r.get("Category", "") +
                         r.get("Region", ""), re.I) and \
                norm(name) not in kerala_desc and not any(
                    re.search(rf"\b{w}\b", norm(name)) for w in KERALA_WORDS):
            continue
        variants = keys(name, aliases_for(name))
        if variants & have:
            report.append(f"Estimate skipped (already covered): {name}")
            continue
        k, p, c, f = (num(r["Calories_per_100g"]), num(r["Protein_g"]),
                      num(r["Carbs_g"]), num(r["Fat_g"]))
        if None in (k, p, c, f):
            continue
        extra = [kerala_desc[norm(name)]] if norm(name) in kerala_desc else []
        foods.append(entry(name, k, p, c, f, "estimate", extra))
        have |= variants
        est_n += 1

    foods.sort(key=lambda x: x["n"].lower())
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(foods, ensure_ascii=False,
                              separators=(",", ":")))
    summary = [
        "# Food library import report",
        "",
        f"- IFCT 2017 raw foods: {ifct_n} (oils/ghee listed as 0 kcal "
        "replaced by standard values)",
        f"- INDB 2025 dishes kept: {indb_n} (dropped: {dropped_fat} oil-"
        f"inflated, {dropped_energy} energy mismatch, {dropped_bad} known "
        "wrong)",
        f"- Estimates (labelled in the app): "
        f"{sum(1 for x in foods if x['s'] == 'estimate')} "
        "(Kerala gaps, everyday fried foods, oils/ghee, reference egg)",
        f"- Total: {len(foods)} foods",
        f"- File: {OUT.relative_to(ROOT)} ({OUT.stat().st_size / 1024:.0f} KB)",
        "",
        "Hand-entered estimates (typical values, labelled 'estimate'): "
        + ", ".join(h[0] for h in HAND_ESTIMATES) + ".",
        "",
        "## Dropped / skipped",
        "",
    ] + [f"- {line}" for line in report]
    REPORT.write_text("\n".join(summary) + "\n")
    print("\n".join(summary[:8]))


if __name__ == "__main__":
    main()
