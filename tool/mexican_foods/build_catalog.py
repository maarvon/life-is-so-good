"""Builds the catalogues in assets/foods/ from the .txt lists and USDA data.

    python3 -I tool/mexican_foods/build_catalog.py SURVEY.json SR_LEGACY.json

The two files are the FNDDS 2021-2023 and SR Legacy JSON downloads from
https://fdc.nal.usda.gov/download-datasets. Every figure comes from them:
the lists only name records and portions. Any reference that does not match
stops the build.
"""

import json
import pathlib
import re
import sys
import unicodedata

HERE = pathlib.Path(__file__).resolve().parent
ASSETS = HERE.parent.parent / "assets/foods"
CATALOGUES = {"foods.txt": "mexican_foods.json", "korean_foods.txt": "korean_foods.json"}

# How far a dish added up from ingredients may be from its published energy.
TOLERANCE = 0.12

# Our name -> FoodData Central nutrient id. Units match MealNutrimentsEntity.
NUTRIENTS = {
    "energyKcal": 1008, "carbohydrates": 1005, "fat": 1004, "proteins": 1003,
    "sugars": 2000, "saturatedFat": 1258, "fiber": 1079,
    "monounsaturatedFat": 1292, "polyunsaturatedFat": 1293,
    "cholesterol": 1253, "sodium": 1093, "potassium": 1092,
    "magnesium": 1090, "calcium": 1087, "iron": 1089, "zinc": 1095,
    "phosphorus": 1091, "vitaminA": 1106, "vitaminC": 1162, "vitaminD": 1114,
    "vitaminB6": 1175, "vitaminB12": 1178, "niacin": 1167,
}
REQUIRED = ("energyKcal", "carbohydrates", "fat", "proteins")


def load(survey_path, legacy_path):
    records = {}
    by_description = {}
    survey = json.loads(pathlib.Path(survey_path).read_text())["SurveyFoods"]
    for food in survey:
        records[food["foodCode"]] = food
        by_description[" ".join(food["description"].split())] = food["foodCode"]
        food["portions"] = {
            p["portionDescription"]: p["gramWeight"]
            for p in food["foodPortions"]
            if p.get("portionDescription") and p["gramWeight"] > 0
        }
    legacy = json.loads(pathlib.Path(legacy_path).read_text())["SRLegacyFoods"]
    for food in legacy:
        records[f"sr{food['ndbNumber']}"] = food
        food["portions"] = {
            p["modifier"]: p["gramWeight"] / (p.get("amount") or 1)
            for p in food["foodPortions"]
            if p.get("modifier")
        }
    for food in records.values():
        found = {n["nutrient"]["id"]: n.get("amount") for n in food["foodNutrients"]}
        food["values"] = [found.get(i) for i in NUTRIENTS.values()]
    return records, by_description


def mix(records, parts):
    """Nutrients per 100 g of a dish, from the grams of each ingredient."""
    total = sum(grams for _, grams in parts)
    values = []
    for i in range(len(NUTRIENTS)):
        each = [(records[ref]["values"][i], grams) for ref, grams in parts]
        known = all(value is not None for value, _ in each)
        values.append(sum(v * g for v, g in each) / total if known else None)
    return values


def portion_weight(record, wanted):
    name, _, factor = wanted.partition("*")
    portions = record["portions"]
    if name in portions:
        weight = portions[name]
    else:
        matches = {w for d, w in portions.items() if d.startswith(name)}
        if len(matches) != 1:
            raise ValueError(f"portion '{name}' not in {portions}")
        weight = matches.pop()
    return weight * float(factor or 1)


def slug(name):
    plain = unicodedata.normalize("NFD", name.lower())
    plain = "".join(c for c in plain if not unicodedata.combining(c))
    return re.sub(r"[^a-z0-9]+", "-", plain).strip("-")


def read_parts(text):
    parts = [p.strip().split(":") for p in text.split("+")]
    return [(ref, float(grams)) for ref, grams in parts]


def build(records, by_description, source, slugs):
    foods, errors = [], []
    for number, line in enumerate((HERE / source).read_text().splitlines(), 1):
        if not line.strip() or line.startswith("#"):
            continue
        try:
            if line.startswith("let "):
                name, _, parts = line[4:].partition("=")
                records[f"@{name.strip()}"] = {"values": mix(records, read_parts(parts))}
                continue
            ref, name, also, portions, *flags = [f.strip() for f in line.split("|")]
            estimated = ref.startswith("mix ")
            if estimated:
                values = mix(records, read_parts(ref[4:]))
                weigh, fdc_id = float, None
            else:
                key = by_description[ref[1:]] if ref.startswith("~") else ref
                record = records[key]
                values, fdc_id = record["values"], record["fdcId"]
                weigh = lambda wanted, record=record: portion_weight(record, wanted)
            missing = [n for n, v in zip(NUTRIENTS, values) if v is None and n in REQUIRED]
            if missing:
                raise ValueError(f"no {missing}")
            identifier = slug(name)
            if identifier in slugs:
                raise ValueError("name used twice")
            slugs.add(identifier)
            names = [a.strip() for a in also.split(";") if a.strip()]
            food = {
                "id": identifier,
                # A dish added up from a typical recipe says so on screen.
                "name": f"{name} (estimado)" if estimated else name,
                "also": [name, *names],
                "per100": [None if v is None else round(v, 2) for v in values],
                "portions": [],
            }
            if fdc_id is not None:
                food["fdcId"] = fdc_id
            if "liquid" in flags:
                food["liquid"] = True
            for portion in filter(None, (p.strip() for p in portions.split(";"))):
                label, _, wanted = portion.partition("=")
                food["portions"].append([f"1 {label}", round(weigh(wanted), 2)])
            for flag in flags:
                if flag.startswith("check="):
                    published = float(flag[6:])
                    energy = values[0] * food["portions"][0][1] / 100
                    if abs(energy / published - 1) > TOLERANCE:
                        raise ValueError(f"{energy:.0f} kcal, published {published:.0f}")
            foods.append(food)
        except (KeyError, ValueError) as error:
            errors.append(f"{source}:{number}: {line[:50]}: {type(error).__name__} {error}")
    return foods, errors


def main():
    records, by_description = load(*sys.argv[1:3])
    slugs = set()
    built = {
        output: build(records, by_description, source, slugs)
        for source, output in CATALOGUES.items()
    }
    errors = [error for _, found in built.values() for error in found]
    if errors:
        sys.exit("\n".join(errors))
    ASSETS.mkdir(parents=True, exist_ok=True)
    source = "U.S. Department of Agriculture, Agricultural Research Service. FoodData Central. fdc.nal.usda.gov (CC0 1.0)"
    for output, (foods, _) in built.items():
        rows = ",\n".join(json.dumps(f, ensure_ascii=False, separators=(",", ":")) for f in foods)
        (ASSETS / output).write_text(
            '{"source":%s,\n"nutrients":%s,\n"foods":[\n%s\n]}\n'
            % (json.dumps(source), json.dumps(list(NUTRIENTS)), rows)
        )
        names = sum(len(f["also"]) for f in foods)
        print(f"{output}: {len(foods)} foods, {names} names, {(ASSETS / output).stat().st_size} bytes")


main()
