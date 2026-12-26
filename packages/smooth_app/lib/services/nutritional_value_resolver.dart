import 'package:openfoodfacts/openfoodfacts.dart';
import 'package:foodscan/services/nutrition_thresholds.dart';

enum NutritionalValueSource { asSold, asPrepared }

class ResolvedNutritionalValue {
  const ResolvedNutritionalValue({required this.value, required this.source});

  final double value;
  final NutritionalValueSource source;
}

/// Resolves label values without merging the product's two preparation states.
class NutritionalValueResolver {
  const NutritionalValueResolver._();

  static final Expando<Map<Nutrient, double>> _preparedValues =
      Expando<Map<Nutrient, double>>('prepared nutritional values');

  static double? _validValue(Object? rawValue) {
    final double? value = switch (rawValue) {
      final num number => number.toDouble(),
      final String text => double.tryParse(text),
      _ => null,
    };
    return value != null && value.isFinite && value >= 0 ? value : null;
  }

  /// Prevents a malformed As Sold number from making OFF model decoding fail.
  /// Null then remains eligible for the prepared-value fallback.
  static Map<String, dynamic>? sanitizeAsSoldValues(
    Map<String, dynamic>? rawNutriments,
  ) {
    if (rawNutriments == null) {
      return null;
    }
    final Map<String, dynamic> sanitized = Map<String, dynamic>.of(
      rawNutriments,
    );
    for (final Nutrient nutrient in Nutrient.values) {
      for (final PerSize perSize in PerSize.values) {
        final String key = '${nutrient.offTag}_${perSize.offTag}';
        if (sanitized.containsKey(key) &&
            sanitized[key] != null &&
            _validValue(sanitized[key]) == null) {
          sanitized[key] = null;
        }
      }
    }
    return sanitized;
  }

  /// Retains prepared values before the OFF SDK's Nutriments parser discards
  /// the unknown `*_prepared*` fields.
  static void attachPreparedValues(
    Product product,
    Map<String, dynamic>? rawNutriments, {
    String? preparedPer,
  }) {
    if (rawNutriments == null) {
      return;
    }
    final Map<Nutrient, double> values = <Nutrient, double>{};
    for (final Nutrient nutrient in Nutrient.values) {
      final String tag = nutrient.offTag;
      final List<Object?> candidates = <Object?>[
        rawNutriments['${tag}_prepared_100g'],
        rawNutriments['${tag}_100g_prepared'],
        if (preparedPer == PerSize.oneHundredGrams.offTag) ...<Object?>[
          rawNutriments['${tag}_prepared'],
          rawNutriments['${tag}_prepared_value'],
        ],
      ];
      for (final Object? candidate in candidates) {
        final double? value = _validValue(candidate);
        if (value != null) {
          values[nutrient] = value;
          break;
        }
      }
    }
    _preparedValues[product] = values;
  }

  static Map<String, dynamic> preparedValuesAsJson(Product product) {
    final Map<Nutrient, double>? values = _preparedValues[product];
    if (values == null) {
      return <String, dynamic>{};
    }
    return <String, dynamic>{
      for (final MapEntry<Nutrient, double> entry in values.entries)
        '${entry.key.offTag}_prepared_100g': entry.value,
    };
  }

  static void copyPreparedValues(Product source, Product target) {
    final Map<Nutrient, double>? values = _preparedValues[source];
    if (values != null) {
      _preparedValues[target] = Map<Nutrient, double>.of(values);
    }
  }

  static ResolvedNutritionalValue? resolve(
    Product product,
    Nutrient nutrient, {
    PerSize perSize = PerSize.oneHundredGrams,
  }) {
    final double? asSold = _validValue(
      product.nutriments?.getValue(nutrient, perSize),
    );
    if (asSold != null) {
      return ResolvedNutritionalValue(
        value: asSold,
        source: NutritionalValueSource.asSold,
      );
    }
    if (perSize != PerSize.oneHundredGrams) {
      return null;
    }
    final double? asPrepared = _preparedValues[product]?[nutrient];
    return asPrepared == null
        ? null
        : ResolvedNutritionalValue(
            value: asPrepared,
            source: NutritionalValueSource.asPrepared,
          );
  }

  static double? value(
    Product product,
    Nutrient nutrient, {
    PerSize perSize = PerSize.oneHundredGrams,
  }) => resolve(product, nutrient, perSize: perSize)?.value;

  static ResolvedNutritionalValue? resolveSalt(Product product) {
    final ResolvedNutritionalValue? salt = resolve(product, Nutrient.salt);
    if (salt?.source == NutritionalValueSource.asSold) {
      return salt;
    }
    final ResolvedNutritionalValue? sodium = resolve(product, Nutrient.sodium);
    if (sodium?.source == NutritionalValueSource.asSold) {
      return ResolvedNutritionalValue(
        value: sodium!.value * NutritionThresholds.sodiumPerSalt,
        source: NutritionalValueSource.asSold,
      );
    }
    if (salt != null) {
      return salt;
    }
    return sodium == null
        ? null
        : ResolvedNutritionalValue(
            value: sodium.value * NutritionThresholds.sodiumPerSalt,
            source: NutritionalValueSource.asPrepared,
          );
  }

  static ResolvedNutritionalValue? resolveSodium(Product product) {
    final ResolvedNutritionalValue? sodium = resolve(product, Nutrient.sodium);
    if (sodium?.source == NutritionalValueSource.asSold) {
      return sodium;
    }
    final ResolvedNutritionalValue? salt = resolve(product, Nutrient.salt);
    if (salt?.source == NutritionalValueSource.asSold) {
      return ResolvedNutritionalValue(
        value: salt!.value / NutritionThresholds.sodiumPerSalt,
        source: NutritionalValueSource.asSold,
      );
    }
    if (sodium != null) {
      return sodium;
    }
    return salt == null
        ? null
        : ResolvedNutritionalValue(
            value: salt.value / NutritionThresholds.sodiumPerSalt,
            source: NutritionalValueSource.asPrepared,
          );
  }
}
