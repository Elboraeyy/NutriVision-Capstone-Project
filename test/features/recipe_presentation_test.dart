import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nutrivision_capstone_project/app/router/app_router.dart';
import 'package:nutrivision_capstone_project/core/widgets/app_network_image.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/datasources/meal_catalog_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/mappers/meal_recipe_mapper.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/models/ingredient_dto.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/models/meal_dto.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/entities/recipe.dart';
import 'package:nutrivision_capstone_project/features/recommendations/presentation/widgets/recipe_details_widgets.dart';
import 'package:nutrivision_capstone_project/main.dart';

// Recipe image loading, ingredient/step presentation, and the Home AI
// suggestion card layout. Plan: agents/tests/features/recipe_presentation.md.

/// Catalog with a single meal so Home always suggests it.
class _OneMealCatalog implements MealCatalogRemoteDataSource {
  _OneMealCatalog(this.title);

  final String title;

  @override
  Future<List<MealDto>> fetchMeals() async => [
    MealDto(
      id: 'meal-1',
      name: title,
      description: 'A catalog meal.',
      category: 'Lunch',
      caloriesKcal: 420,
      proteinG: 30,
      carbohydratesG: 40,
      fatG: 12,
      imageUrl: 'https://example.invalid/meal-1.jpg',
    ),
  ];
}

Recipe _recipe({
  List<(String, String)> ingredients = const [],
  List<(String, String)> steps = const [],
}) => MealRecipeMapper.toRecipe(
  MealDto.fromJson({
    'id': 'r1',
    'name': 'Ful medames',
    'ingredients': [
      for (var i = 0; i < ingredients.length; i++)
        {'id': i, 'name': ingredients[i].$1, 'quantity': ingredients[i].$2},
    ],
    'preparation_steps': [
      for (var i = 0; i < steps.length; i++)
        {
          'id': i,
          'step_number': int.parse(steps[i].$1),
          'instruction': steps[i].$2,
        },
    ],
  }),
);

Future<void> _pumpSection(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(390, 844),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  group('Ingredient mapping', () {
    (String, String) split(String name, [String? quantity]) {
      final i = MealRecipeMapper.toIngredient(
        IngredientDto(id: 1, mealId: 'm', name: name, quantity: quantity),
      );
      return (i.name, i.amount);
    }

    test('splits a trailing amount off the stored name', () {
      expect(split('fava beans 250 g', 'as listed'), ('Fava beans', '250 g'));
      expect(split('fava beans 250 g', ' AS LISTED '), ('Fava beans', '250 g'));
      expect(split('fava beans 250 g', '250 g'), ('Fava beans', '250 g'));
      expect(split('Olive Oil 2 tbsp'), ('Olive Oil', '2 tbsp'));
      expect(split('eggs 2'), ('Eggs', '2'));
      expect(split('onion 1 medium'), ('Onion', '1 medium'));
      expect(split('water 1-2 cups'), ('Water', '1-2 cups'));
      expect(split('sugar ½ tsp'), ('Sugar', '½ tsp'));
      expect(split('rice 200g'), ('Rice', '200g'));
    });

    test('keeps names without a trailing amount whole, first letter '
        'capitalized', () {
      expect(split('salt to taste', 'as listed'), ('Salt to taste', ''));
      expect(split('vitamin b12 drops'), ('Vitamin b12 drops', ''));
      expect(split('chicken (300 g)'), ('Chicken (300 g)', ''));
      expect(split('lemon', '1 juiced'), ('Lemon', '1 juiced'));
      expect(split('salt'), ('Salt', ''));
    });
  });

  group('Recipe details sections', () {
    testWidgets('ingredients show name and amount, never "as listed"', (
      tester,
    ) async {
      await _pumpSection(
        tester,
        RecipeIngredientsSection(
          recipe: _recipe(
            ingredients: [
              ('fava beans 250 g', 'as listed'),
              ('lemon', '1 juiced'),
              ('cumin 1 tsp', '1 tsp'),
            ],
          ),
        ),
      );

      // "name · amount" rows like the original design; the amount comes
      // from the end of the stored name, never from "as listed".
      expect(find.text('Fava beans'), findsOneWidget);
      expect(find.text('250 g'), findsOneWidget);
      expect(find.text('1 juiced'), findsOneWidget);
      expect(find.text('Cumin'), findsOneWidget);
      expect(find.text('1 tsp'), findsOneWidget);
      expect(find.text('as listed'), findsNothing);
      expect(find.bySemanticsLabel('Fava beans, 250 g'), findsOneWidget);
      expect(find.bySemanticsLabel('Lemon, 1 juiced'), findsOneWidget);
      // Amounts are right-aligned on the same row as their name.
      final name = tester.getRect(find.text('Fava beans'));
      final amount = tester.getRect(find.text('250 g'));
      expect(amount.left, greaterThan(name.right));
      expect(amount.top, closeTo(name.top, 0.5));
    });

    for (final (size, scale) in const [
      (Size(320, 568), 1.3),
      (Size(390, 844), 1.0),
    ]) {
      testWidgets('long ingredients and steps wrap without overflow '
          '(${size.width.toInt()} @ $scale)', (tester) async {
        const longName =
            'Extra virgin olive oil from the first cold pressing of green '
            'Koroneiki olives 2 tablespoons, plus more for drizzling';
        const longStep =
            'Simmer the soaked fava beans gently with the garlic, cumin and '
            'enough water to cover for about forty minutes, stirring now and '
            'then and adding water if the pot starts to look dry.';
        await _pumpSection(
          tester,
          Column(
            children: [
              RecipeIngredientsSection(
                recipe: _recipe(
                  ingredients: [(longName, 'about 2 heaped tablespoons')],
                ),
              ),
              RecipeCookingStepsSection(
                recipe: _recipe(steps: [('1', longStep)]),
              ),
            ],
          ),
          size: size,
          textScale: scale,
        );

        expect(tester.takeException(), isNull);
        final name = tester.getRect(find.text(longName));
        expect(name.height, greaterThan(30), reason: 'wraps to more lines');
        expect(name.right, lessThanOrEqualTo(size.width - 20));
      });
    }

    test(
      'step instructions start with a capital letter, wording unchanged',
      () {
        final steps = _recipe(
          steps: [
            ('1', 'Season beef and onion'),
            ('2', 'sear until browned and cooked'),
            ('3', 'wrap with pickles and sauce.'),
          ],
        ).steps;
        expect(steps.map((s) => s.description), [
          'Season beef and onion',
          'Sear until browned and cooked',
          'Wrap with pickles and sauce.',
        ]);
      },
    );

    testWidgets('steps are numbered 1…n in step_number order without titles', (
      tester,
    ) async {
      await _pumpSection(
        tester,
        RecipeCookingStepsSection(
          recipe: _recipe(
            steps: [('30', 'Serve warm.'), ('10', 'Soak.'), ('20', 'Simmer.')],
          ),
        ),
      );

      final soak = tester.getTopLeft(find.text('Soak.')).dy;
      final simmer = tester.getTopLeft(find.text('Simmer.')).dy;
      final serve = tester.getTopLeft(find.text('Serve warm.')).dy;
      expect(soak, lessThan(simmer));
      expect(simmer, lessThan(serve));
      expect(find.bySemanticsLabel('Step 1 of 3. Soak.'), findsOneWidget);
      expect(find.bySemanticsLabel('Step 3 of 3. Serve warm.'), findsOneWidget);
      // No empty title Text and no empty timing line.
      expect(find.text(''), findsNothing);
      expect(find.textContaining('Prep'), findsNothing);
    });
  });

  group('AppNetworkImage', () {
    late NetworkImageBytesCache original;
    setUp(() => original = NetworkImageBytesCache.instance);
    tearDown(() {
      NetworkImageBytesCache.instance = original;
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
    });

    test('decodes near the display size in shared 256 px steps', () {
      // 96×130 thumbnail at 3×: max(96, 130 × 1.5) × 3 = 585 → 768.
      expect(AppNetworkImage.decodeWidthFor(96, 130, 3), 768);
      // Full-width 350×230 hero at 3×: 1050 → 1280.
      expect(AppNetworkImage.decodeWidthFor(350, 230, 3), 1280);
      expect(AppNetworkImage.decodeWidthFor(10, 10, 1), 256);
      expect(AppNetworkImage.decodeWidthFor(2000, 2000, 3), 1536);
      expect(
        AppNetworkImage.decodeWidthFor(double.infinity, double.infinity, 3),
        256,
      );
    });

    test('downloads each URL once and shares it across sizes', () async {
      var fetches = 0;
      final cache = NetworkImageBytesCache(
        fetcher: (url) async {
          fetches++;
          return Uint8List.fromList([1, 2, 3]);
        },
      );
      await Future.wait([cache.load('https://a'), cache.load('https://a')]);
      await cache.load('https://a');
      expect(fetches, 1);
      expect(cache.downloadCount, 1);
      expect(cache.contains('https://a'), isTrue);

      expect(
        const CachedNetworkImageProvider('https://a'),
        const CachedNetworkImageProvider('https://a'),
      );
      // Different decode sizes reuse the same byte source.
      final small =
          AppNetworkImage.providerFor('https://a', 256) as ResizeImage;
      final large =
          AppNetworkImage.providerFor('https://a', 1280) as ResizeImage;
      expect(small.imageProvider, large.imageProvider);
    });

    test('evicts least recently used bytes past the size limit', () async {
      final cache = NetworkImageBytesCache(
        maxBytes: 10,
        fetcher: (url) async => Uint8List(4),
      );
      await cache.load('https://a');
      await cache.load('https://b');
      await cache.load('https://a'); // a is now most recent.
      await cache.load('https://c'); // 12 bytes > 10: evicts b.
      expect(cache.contains('https://a'), isTrue);
      expect(cache.contains('https://b'), isFalse);
      expect(cache.contains('https://c'), isTrue);
    });

    test('does not cache failures, so a later visit retries', () async {
      var fail = true;
      final cache = NetworkImageBytesCache(
        fetcher: (url) async {
          if (fail) throw Exception('offline');
          return Uint8List(1);
        },
      );
      await expectLater(cache.load('https://a'), throwsException);
      fail = false;
      expect(await cache.load('https://a'), hasLength(1));
      expect(cache.downloadCount, 2);
    });

    testWidgets('shows the fallback for a non-http URL', (tester) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: AppNetworkImage(
            url: '',
            placeholder: Text('loading'),
            fallback: Text('fallback'),
          ),
        ),
      );
      expect(find.text('fallback'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('shows the placeholder at once and the fallback on error', (
      tester,
    ) async {
      final pending = Completer<Uint8List>();
      NetworkImageBytesCache.instance = NetworkImageBytesCache(
        fetcher: (url) => pending.future,
      );
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 100,
            height: 100,
            child: AppNetworkImage(
              url: 'https://example.invalid/error.jpg',
              placeholder: Text('loading'),
              fallback: Text('fallback'),
            ),
          ),
        ),
      );
      expect(find.text('loading'), findsOneWidget);

      pending.completeError(Exception('404'));
      await tester.pump();
      await tester.pump();
      expect(find.text('fallback'), findsOneWidget);
      expect(find.text('loading'), findsNothing);
    });

    testWidgets('loads only photos near the visible part of a long list', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final requested = <String>{};
      NetworkImageBytesCache.instance = NetworkImageBytesCache(
        fetcher: (url) {
          requested.add(url);
          return Completer<Uint8List>().future; // Never completes.
        },
      );
      // A Column inside a SingleChildScrollView builds every card at once,
      // like Recipe Search; the photos must still load lazily.
      await tester.pumpWidget(
        MaterialApp(
          home: SingleChildScrollView(
            child: Column(
              children: [
                for (var i = 0; i < 50; i++)
                  SizedBox(
                    height: 150,
                    child: AppNetworkImage(
                      url: 'https://example.invalid/lazy-$i.jpg',
                      placeholder: const ColoredBox(color: Colors.green),
                      fallback: const SizedBox(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      // 844 px viewport + 195 px look-ahead → about 7 photos, not 50.
      expect(requested.length, inInclusiveRange(5, 9));

      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -1500),
      );
      await tester.pump();
      expect(requested.length, greaterThan(9));
      expect(requested.length, lessThan(50));
    });
  });

  group('Home AI suggestion card', () {
    Future<Map<String, double>> layoutFor(
      WidgetTester tester,
      String title,
    ) async {
      SharedPreferences.setMockInitialValues({});
      AppRouter.router.go('/home');
      await tester.pumpWidget(
        NutriVisionApp(
          key: UniqueKey(),
          mealCatalogDataSource: _OneMealCatalog(title),
        ),
      );
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(tester.takeException(), isNull);
      // The card is below the fold on small phones.
      final position = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();

      final label = tester.getRect(find.text('Suggested for you'));
      // The full title is shown: never truncated with "…".
      final titleText = tester.widget<Text>(find.text(title));
      expect(titleText.maxLines, isNull);
      expect(titleText.overflow, isNot(TextOverflow.ellipsis));
      final paragraph = tester.renderObject<RenderParagraph>(find.text(title));
      expect(paragraph.didExceedMaxLines, isFalse);
      final lineHeight =
          MediaQuery.textScalerOf(
            tester.element(find.text(title)),
          ).scale(titleText.style!.fontSize!) *
          titleText.style!.height!;
      final titleRect = tester.getRect(find.text(title));
      final photo = tester.getRect(
        find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == '_HomeFoodImage',
        ),
      );
      expect(
        titleRect.right,
        lessThanOrEqualTo(photo.left),
        reason: 'the title must not overlap the photo',
      );
      double top(Finder finder) => tester.getRect(finder).top - label.top;
      return {
        'lines': (titleRect.height / lineHeight).roundToDouble(),
        'title': titleRect.center.dy - label.top,
        'nutrition': top(find.textContaining('g carbs')),
        'actions': top(find.bySemanticsLabel('Add to diary')),
      };
    }

    for (final (size, scale) in const [
      (Size(390, 844), 1.0),
      (Size(320, 568), 1.3),
    ]) {
      testWidgets('one- and two-line titles share one layout; longer titles '
          'show in full (${size.width.toInt()} @ $scale)', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        // Test glyphs are square, so these lengths give 1, 2, and 3+ lines.
        final short = await layoutFor(tester, 'Ful');
        // Which name takes exactly two lines depends on the screen width.
        var twoLines = await layoutFor(tester, 'Ful medames');
        if (twoLines['lines'] != 2) {
          twoLines = await layoutFor(tester, 'Ful mash');
        }
        final veryLong = await layoutFor(
          tester,
          'Slow-roasted Mediterranean chickpea, spinach and sweet potato '
          'stew with lemon tahini',
        );
        expect(short['lines'], 1);
        expect(twoLines['lines'], 2);
        expect(veryLong['lines'], greaterThan(2));

        for (final key in ['nutrition', 'actions']) {
          expect(twoLines[key], closeTo(short[key]!, 0.5), reason: key);
          // Extra lines push the rest down instead of being cut off.
          expect(veryLong[key], greaterThan(short[key]!), reason: key);
        }
        // A one-line title sits in the middle of the reserved area.
        expect(short['title'], closeTo(twoLines['title']!, 0.5));
      });
    }
  });
}
