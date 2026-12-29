# Dish ideas

`assets/foods/dishes.json` holds what the pantry tab can cook with: the
ingredients it recognises and the dishes it suggests. It is written by hand;
the recipes are original. No nutrition figure is in it: each ingredient names a
food of `mexican_foods.json`, and a dish is added up from those.

## Ingredients

`food` is an id in the catalogue, absent for seasonings that add next to
nothing. Chile poblano uses the green pepper's figures. `in` is the name inside
a sentence when it is not `name` in lower case, `cooked` the same once cooked.
`basic` ingredients are taken for granted.

## Dishes

Amounts are for one person, cooked weight. An item is
`id:grams:household measure`; `|` separates alternatives, the first being the
default, and a leading `?` marks one the dish can do without. `{n}` in the name
or a step is item n, `{nc}` the same once cooked. An item named in the title
varies: each alternative at home is an idea of its own.

`test/features/pantry/dish_book_test.dart` adds up every combination and holds
it to what the app calls nutritious, per portion:

- meals: 250 to 700 kcal, at least 11 g of protein and 3 g of fibre, at most
  10 g of saturated fat and 1,100 mg of sodium, and a vegetable, fruit or
  legume that is not optional;
- snacks: at most 350 kcal, and at least 3 g of protein or fibre.
