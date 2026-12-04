import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/utils/allergens.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/mappers/meal_recipe_mapper.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/models/ingredient_dto.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/models/meal_dto.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/entities/recipe.dart';

/// Allergy safety: the catalog has no allergen data, so allergens are
/// detected from the ingredient names, and every comparison uses one
/// vocabulary ("Dairy" is "Milk", "Wheat" is "Gluten").
void main() {
  Set<String> detect(List<String> texts) => Allergens.detect(texts);

  group('Allergens.canonicalOf and conflicts', () {
    test('the two allergy lists in the app mean the same thing', () {
      expect(Allergens.canonicalOf('Dairy'), Allergens.milk);
      expect(Allergens.canonicalOf('milk'), Allergens.milk);
      expect(Allergens.canonicalOf('Wheat'), Allergens.gluten);
      expect(Allergens.canonicalOf('Gluten'), Allergens.gluten);
      expect(Allergens.canonicalOf('Peanut'), Allergens.peanuts);
    });

    test('an unknown label is kept as it is', () {
      expect(Allergens.canonicalOf(' Kiwi '), 'Kiwi');
      expect(Allergens.conflicts({'Kiwi'}, {'kiwi'}), isTrue);
    });

    test('a Dairy template conflicts with a Milk user, and the reverse', () {
      expect(Allergens.conflicts({'Dairy'}, {'Milk'}), isTrue);
      expect(Allergens.conflicts({'Milk'}, {'Dairy'}), isTrue);
      expect(Allergens.conflicts({'Gluten'}, {'Wheat'}), isTrue);
      expect(Allergens.conflicts({'Fish'}, {'Milk'}), isFalse);
      expect(Allergens.conflicts({'Milk'}, <String>{}), isFalse);
    });

    test('matching returns the user\'s allergens in canonical names', () {
      expect(Allergens.matching({'Dairy', 'Eggs', 'Fish'}, {'milk', 'fish'}), {
        'Milk',
        'Fish',
      });
    });
  });

  group('Allergens.detect', () {
    test('finds dairy in cheese, butter, cream, and yogurt', () {
      expect(detect(['fresh mozzarella 100 g']), {Allergens.milk});
      expect(detect(['Greek yogurt']), {Allergens.milk});
      expect(detect(['1 tbsp butter']), {Allergens.milk});
      expect(detect(['heavy cream']), {Allergens.milk});
      expect(detect(['grated parmesan']), {Allergens.milk});
    });

    test('plant milks and butters are not dairy', () {
      expect(detect(['coconut milk']), isEmpty);
      expect(detect(['almond milk']), {Allergens.treeNuts});
      expect(detect(['soy milk']), {Allergens.soy});
      expect(detect(['peanut butter']), {Allergens.peanuts});
      expect(detect(['cocoa butter']), isEmpty);
      expect(detect(['butternut squash']), isEmpty);
    });

    test('words that only contain an allergen word are not flagged', () {
      expect(detect(['eggplant']), isEmpty);
      expect(detect(['ground nutmeg']), isEmpty);
      expect(detect(['buckwheat groats']), isEmpty);
    });

    test('finds eggs, gluten, soy, fish, shellfish, sesame, and nuts', () {
      expect(detect(['2 eggs']), {Allergens.eggs});
      expect(detect(['whole wheat pasta']), {Allergens.gluten});
      expect(detect(['firm tofu']), {Allergens.soy});
      expect(detect(['salmon fillet']), {Allergens.fish});
      expect(detect(['shrimp']), {Allergens.shellfish});
      expect(detect(['tahini sauce']), {Allergens.sesame});
      expect(detect(['hummus']), {Allergens.sesame});
      expect(detect(['chopped walnuts']), {Allergens.treeNuts});
      expect(detect(['roasted peanuts']), {Allergens.peanuts});
    });

    test('soy sauce is soy and gluten', () {
      expect(detect(['soy sauce']), {Allergens.soy, Allergens.gluten});
    });

    test('gluten-free flours and noodles are not gluten', () {
      expect(detect(['almond flour']), {Allergens.treeNuts});
      expect(detect(['rice noodles']), isEmpty);
      expect(detect(['chickpea flour']), isEmpty);
      expect(detect(['corn tortillas']), isEmpty);
    });

    test('several ingredients add up', () {
      expect(
        detect(['chicken breast', 'mozzarella', 'basil', 'cherry tomatoes']),
        {Allergens.milk},
      );
    });
  });

  group('catalog recipes carry detected allergens', () {
    Recipe recipeWith(List<String> ingredients, {String name = 'Dish'}) =>
        MealRecipeMapper.toRecipe(
          MealDto(
            id: 'm1',
            name: name,
            ingredients: [
              for (var i = 0; i < ingredients.length; i++)
                IngredientDto(id: i, mealId: 'm1', name: ingredients[i]),
            ],
          ),
        );

    test('a recipe with mozzarella is not safe for a milk allergy', () {
      final caprese = recipeWith([
        'chicken breast',
        'fresh mozzarella',
        'tomatoes',
      ], name: 'Caprese Chicken');

      expect(caprese.allergens, {Allergens.milk});
      expect(caprese.isSafeFor({'Milk'}), isFalse);
      expect(caprese.isSafeFor({'Dairy'}), isFalse);
      expect(caprese.isSafeFor({'Peanuts'}), isTrue);
    });

    // An allergy the user typed (owner request, 2026-12-03) is matched
    // against the recipe's title and ingredient names.
    test('a recipe naming an allergy the user added is not safe', () {
      final chicken = recipeWith([
        'chicken breast',
        'dijon mustard',
        'honey',
      ], name: 'Glazed Chicken');

      expect(chicken.isSafeFor({'Mustard'}), isFalse);
      expect(chicken.isSafeFor({'mustard '}), isFalse);
      expect(chicken.isSafeFor({'Kiwi'}), isTrue);
    });

    test('a plural allergy matches the singular ingredient', () {
      final bowl = recipeWith(['fresh strawberry', 'oats'], name: 'Bowl');

      expect(bowl.isSafeFor({'Strawberries'}), isFalse);
      expect(bowl.isSafeFor({'Tomatoes'}), isTrue);
    });

    test('a recipe without allergen ingredients stays safe', () {
      final bowl = recipeWith(['quinoa', 'chicken breast', 'spinach']);

      expect(bowl.allergens, isEmpty);
      expect(bowl.isSafeFor({'Milk', 'Peanuts', 'Gluten'}), isTrue);
    });

    test('the title counts too', () {
      expect(recipeWith(['rice'], name: 'Shrimp fried rice').allergens, {
        Allergens.shellfish,
      });
    });
  });

  group('Allergens.matchingIn', () {
    test('a food warns for a known allergen and for one the user added', () {
      expect(
        Allergens.matchingIn({Allergens.milk}, ['Mustard cheese toast'], {
          'Dairy',
          'Mustard',
          'Kiwi',
        }),
        {Allergens.milk, 'Mustard'},
      );
    });

    test('a known allergen is not matched by name a second time', () {
      expect(Allergens.matchingIn(const {}, ['Milk tea'], {'Milk'}), isEmpty);
    });
  });
}
