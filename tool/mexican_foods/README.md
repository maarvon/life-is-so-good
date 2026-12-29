# Mexican food catalogue

`assets/foods/mexican_foods.json` lets the app find everyday Mexican foods by
their Spanish names, offline. It is generated; do not edit it by hand.

## Source and licence

All figures come from USDA FoodData Central, which is in the public domain
(CC0 1.0): FNDDS 2021-2023 and SR Legacy (April 2018).

> U.S. Department of Agriculture, Agricultural Research Service. FoodData
> Central. fdc.nal.usda.gov

The INCMNSZ/CONABIO table of Mexican foods was considered and is not used: no
licence allowing redistribution was found.

## Rebuilding

Download the two JSON files from <https://fdc.nal.usda.gov/download-datasets>:

    python3 -I tool/mexican_foods/build_catalog.py surveyDownload.json FoodData_Central_sr_legacy_food_json_2018-04.json

## foods.txt

    record | name | other names; ... | portion=USDA portion; ... | liquid

- **record** is an FNDDS food code, `sr` and an SR Legacy NDB number, or `~`
  and an exact FNDDS description.
- `mix code:grams + ...` adds a dish up from its ingredients, for the few that
  USDA has no record of. The grams are a typical recipe, not a measurement, so
  the app shows "(estimado)" after the name.
- **other names** are what people call the food. Accents and plurals need no
  entry of their own. A name may belong to one food only.
- **portions** give the household word and the USDA portion whose weight it
  takes, optionally with `*factor`. The first is the default. A measure the
  parser knows (`lib/features/add_meal/util/spanish_meal_text.dart`) must be
  spelled the same here.
