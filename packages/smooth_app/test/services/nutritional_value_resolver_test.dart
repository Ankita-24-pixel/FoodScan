import 'package:flutter_test/flutter_test.dart';
import 'package:openfoodfacts/openfoodfacts.dart';
import 'package:foodscan/data_models/family_member.dart';
import 'package:foodscan/services/family_product_assessment.dart';
import 'package:foodscan/services/nutrition_badge_evaluator.dart';
import 'package:foodscan/services/nutritional_value_resolver.dart';

void main() {
  Product productWith({
    Nutriments? nutriments,
    Map<String, dynamic>? prepared,
    String? preparedPer = '100g',
  }) {
    final Product product = Product(
      barcode: '1234567890123',
      categoriesTags: <String>['en:foods'],
      ingredientsText: 'Wheat flour, seasoning',
      nutriments: nutriments,
    );
    NutritionalValueResolver.attachPreparedValues(
      product,
      prepared,
      preparedPer: preparedPer,
    );
    return product;
  }

  Nutriments sold({double? sugar, double? salt, double? saturates}) =>
      Nutriments.empty()
        ..setValue(Nutrient.sugars, PerSize.oneHundredGrams, sugar)
        ..setValue(Nutrient.salt, PerSize.oneHundredGrams, salt)
        ..setValue(Nutrient.saturatedFat, PerSize.oneHundredGrams, saturates);

  test('uses As Sold values when available', () {
    final Product product = productWith(
      nutriments: sold(sugar: 2, salt: 0.4, saturates: 1),
    );

    expect(
      NutritionalValueResolver.resolve(product, Nutrient.salt)?.source,
      NutritionalValueSource.asSold,
    );
    expect(NutritionalValueResolver.value(product, Nutrient.salt), 0.4);
  });

  test('prefers As Sold independently when both sources exist', () {
    final Product product = productWith(
      nutriments: sold(sugar: 2, salt: 0.4, saturates: 1),
      prepared: <String, dynamic>{
        'sugars_prepared_100g': 20,
        'salt_prepared_100g': 4,
        'saturated-fat_prepared_100g': 10,
      },
    );

    expect(
      NutritionalValueResolver.resolve(product, Nutrient.salt)?.source,
      NutritionalValueSource.asSold,
    );
    expect(NutritionalValueResolver.value(product, Nutrient.salt), 0.4);
  });

  test('salt and sodium conversions do not cross preparation states', () {
    final Product product = productWith(
      nutriments: Nutriments.empty()
        ..setValue(Nutrient.sodium, PerSize.oneHundredGrams, 0.1),
      prepared: <String, dynamic>{'salt_prepared_100g': 2.5},
    );

    expect(
      NutritionalValueResolver.resolveSalt(product)?.value,
      closeTo(0.25, 0.0001),
    );
    expect(
      NutritionalValueResolver.resolveSalt(product)?.source,
      NutritionalValueSource.asSold,
    );
  });

  test('falls back to prepared-only values and retains zeros', () {
    final Product product = productWith(
      prepared: <String, dynamic>{
        'energy-kcal_prepared_100g': 0,
        'fat_prepared_100g': 3.5,
        'salt_prepared_100g': 1.2,
      },
    );

    expect(
      NutritionalValueResolver.resolve(product, Nutrient.energyKCal)?.value,
      0,
    );
    expect(
      NutritionalValueResolver.resolve(product, Nutrient.energyKCal)?.source,
      NutritionalValueSource.asPrepared,
    );
    expect(NutritionalValueResolver.value(product, Nutrient.fat), 3.5);
    expect(NutritionalValueResolver.value(product, Nutrient.salt), 1.2);
  });

  test('resolves per-nutrient and does not infer missing values', () {
    final Product product = productWith(
      nutriments: sold(sugar: 0, salt: null),
      prepared: <String, dynamic>{
        'sugars_prepared_100g': 9,
        'salt_prepared_100g': 1.7,
        'saturated-fat_prepared_100g': null,
      },
    );

    expect(NutritionalValueResolver.value(product, Nutrient.sugars), 0);
    expect(NutritionalValueResolver.value(product, Nutrient.salt), 1.7);
    expect(
      NutritionalValueResolver.value(product, Nutrient.saturatedFat),
      isNull,
    );
  });

  test('returns missing when neither source has a valid value', () {
    final Product product = productWith(
      nutriments: sold(sugar: null, salt: null, saturates: null),
      prepared: <String, dynamic>{
        'sugars_prepared_100g': null,
        'salt_prepared_100g': -1,
        'saturated-fat_prepared_100g': 'unknown',
      },
    );

    expect(NutritionalValueResolver.value(product, Nutrient.sugars), isNull);
    expect(NutritionalValueResolver.value(product, Nutrient.salt), isNull);
    expect(
      NutritionalValueResolver.value(product, Nutrient.saturatedFat),
      isNull,
    );
  });

  test('sanitizes an invalid raw As Sold value before model decoding', () {
    final Map<String, dynamic> raw = <String, dynamic>{
      'salt_100g': 'invalid',
      'salt_prepared_100g': 1.8,
    };
    final Nutriments parsed = Nutriments.fromJson(
      NutritionalValueResolver.sanitizeAsSoldValues(raw)!,
    );
    final Product product = productWith(nutriments: parsed, prepared: raw);

    expect(NutritionalValueResolver.value(product, Nutrient.salt), 1.8);
    expect(
      NutritionalValueResolver.resolve(product, Nutrient.salt)?.source,
      NutritionalValueSource.asPrepared,
    );
  });

  test('ignores invalid and null values but accepts zero', () {
    final Product product = productWith(
      nutriments: sold(sugar: double.nan, salt: double.infinity),
      prepared: <String, dynamic>{
        'sugars_prepared_100g': 'not-a-number',
        'salt_prepared_100g': -1,
        'saturated-fat_prepared_100g': 0,
      },
    );

    expect(NutritionalValueResolver.value(product, Nutrient.sugars), isNull);
    expect(NutritionalValueResolver.value(product, Nutrient.salt), isNull);
    expect(NutritionalValueResolver.value(product, Nutrient.saturatedFat), 0);
  });

  test('only uses prepared non-100g keys when API specifies 100g', () {
    final Product perServing = productWith(
      prepared: <String, dynamic>{'salt_prepared': 1.7},
      preparedPer: 'serving',
    );
    final Product perHundredGrams = productWith(
      prepared: <String, dynamic>{'salt_prepared': 1.7},
    );

    expect(NutritionalValueResolver.value(perServing, Nutrient.salt), isNull);
    expect(NutritionalValueResolver.value(perHundredGrams, Nutrient.salt), 1.7);
  });

  test('prepared values can be copied and serialized separately', () {
    final Product source = productWith(
      prepared: <String, dynamic>{'salt_prepared_100g': 1.2},
    );
    final Product copy = Product();
    final Product restored = Product();
    NutritionalValueResolver.copyPreparedValues(source, copy);
    NutritionalValueResolver.attachPreparedValues(
      restored,
      NutritionalValueResolver.preparedValuesAsJson(source),
      preparedPer: '100g',
    );

    expect(NutritionalValueResolver.value(copy, Nutrient.salt), 1.2);
    expect(NutritionalValueResolver.value(restored, Nutrient.salt), 1.2);
    expect(
      NutritionalValueResolver.preparedValuesAsJson(source),
      <String, dynamic>{'salt_prepared_100g': 1.2},
    );
  });

  test('Maggi OFF prepared data informs family checks and badges', () {
    final Product maggi = productWith(
      nutriments: Nutriments.empty(),
      prepared: <String, dynamic>{
        'energy-kcal_prepared_100g': 384,
        'fat_prepared_100g': 12.5,
        'added-sugars_prepared_100g': 1.3,
        'sugars_prepared_100g': 1.8,
        'salt_prepared_100g': 2.57075,
        'sodium_prepared_100g': 1.0283,
        'saturated-fat_prepared_100g': 8.2,
      },
    )..barcode = '8901058000290';

    final FamilyProductAssessment result = const FamilyProductAssessor().assess(
      maggi,
      const FamilyMember(id: 'adult', name: 'Adult', age: 30),
    );
    expect(result.status, FamilySuitability.limitOrAvoid);
    expect(result.reasons.join(' '), contains('High salt: 2.57 g'));
    expect(result.reasons.join(' '), contains('High saturated fat: 8.2 g'));
    expect(result.reasons.join(' '), isNot(contains('Missing total sugar')));
    expect(
      const NutritionBadgeEvaluator().evaluate(maggi),
      containsAll(<NutritionBadge>[
        NutritionBadge.highSodium,
        NutritionBadge.highSaturatedFat,
        NutritionBadge.containsAddedSugar,
      ]),
    );
    expect(
      const NutritionBadgeEvaluator().evaluate(maggi),
      isNot(contains(NutritionBadge.highSugar)),
    );
    expect(
      const NutritionBadgeEvaluator().evaluate(maggi),
      isNot(contains(NutritionBadge.highCalories)),
    );
  });
}
