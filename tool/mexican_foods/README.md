# Bundled food catalogues

`assets/foods/mexican_foods.json` and `korean_foods.json` let the app find
everyday Mexican and Korean foods by the names a Spanish speaker uses, offline.
They are generated from `foods.txt` and `korean_foods.txt`; do not edit them by
hand.

## Source and licence

All figures come from USDA FoodData Central, which is in the public domain
(CC0 1.0): FNDDS 2021-2023 and SR Legacy (April 2018).

> U.S. Department of Agriculture, Agricultural Research Service. FoodData
> Central. fdc.nal.usda.gov

The INCMNSZ/CONABIO table of Mexican foods was considered and is not used: no
licence allowing redistribution was found.

USDA has few Korean dishes, so most of `korean_foods.txt` is added up from
ingredients. Where South Korea's food ministry publishes the energy of a
restaurant serving (외식 영양성분 자료집, 2012, foodsafetykorea.go.kr), `check=`
holds that figure and the build stops if ours is more than 12% away. The
published figures are only compared with, never shipped: the booklet states no
licence.

## Rebuilding

Download the two JSON files from <https://fdc.nal.usda.gov/download-datasets>:

    python3 -I tool/mexican_foods/build_catalog.py surveyDownload.json FoodData_Central_sr_legacy_food_json_2018-04.json

## foods.txt and korean_foods.txt

    record | name | other names; ... | portion=USDA portion; ... | liquid | check=kcal
    let name = code:grams + ...

- **record** is an FNDDS food code, `sr` and an SR Legacy NDB number, or `~`
  and an exact FNDDS description.
- `mix code:grams + ...` adds a dish up from its ingredients, for the few that
  USDA has no record of. The grams are a typical recipe, not a measurement, so
  the app shows "(estimado)" after the name.
- `let` names a mix that others use as an ingredient, written `@name`.
- `check=` is the published energy of the first portion, for a mix.
- **other names** are what people call the food. Accents and plurals need no
  entry of their own. A name may belong to one food only.
- **portions** give the household word and the USDA portion whose weight it
  takes, optionally with `*factor`. The first is the default. A measure the
  parser knows (`lib/features/add_meal/util/spanish_meal_text.dart`) must be
  spelled the same here.
