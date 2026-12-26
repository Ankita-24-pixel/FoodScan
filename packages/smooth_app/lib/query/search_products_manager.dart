import 'package:flutter/foundation.dart';
import 'package:http/http.dart';
import 'package:openfoodfacts/openfoodfacts.dart';
import 'package:foodscan/services/nutritional_value_resolver.dart';

/// Type of "search products" action.
enum SearchProductsType {
  /// For heavy background tasks like offline downloads.
  background,

  /// For live user interactions in the app.
  live,

  /// For counts like "number of products I edited".
  count;

  /// General threshold: 10 requests per minute.
  static final TooManyRequestsManager _generalRequestManager =
      TooManyRequestsManager(
        maxCount: 10,
        duration: const Duration(minutes: 1),
      );

  /// Specific threshold for background tasks.
  static final TooManyRequestsManager _backgroundRequestManager =
      TooManyRequestsManager(maxCount: 3, duration: const Duration(minutes: 1));

  /// Specific threshold for count tasks.
  ///
  /// For the record there are currently 4 counts displayed.
  static final TooManyRequestsManager _countRequestManager =
      TooManyRequestsManager(maxCount: 4, duration: const Duration(minutes: 1));

  Future<void> _specificWaitIfNeeded() async => switch (this) {
    SearchProductsType.background => _backgroundRequestManager.waitIfNeeded(),
    SearchProductsType.count => _countRequestManager.waitIfNeeded(),
    SearchProductsType.live => null,
  };

  Future<void> waitIfNeeded() async {
    await _specificWaitIfNeeded();
    await _generalRequestManager.waitIfNeeded();
  }
}

/// Management of "search products" access limitations.
class SearchProductsManager {
  SearchProductsManager._();

  static Future<SearchResult> searchProducts(
    final User? user,
    final AbstractQueryConfiguration configuration, {
    required final UriProductHelper uriHelper,
    required final SearchProductsType type,
  }) async {
    await type.waitIfNeeded();

    // It's better to do the HTTP actions outside of "compute", because
    // there are init phases for HTTP (like user agent and SSL certificates)
    // that would need to be somehow replicated for a new "compute thread".
    // Besides, putting HTTP in "compute" wouldn't improve the performances.
    final Response response = await configuration.getResponse(user, uriHelper);
    TooManyRequestsException.check(response);

    final _DecodedProducts decoded = await compute(
      _decodeProducts,
      response.body,
    );
    final SearchResult result = decoded.result;
    if (result.products != null) {
      for (
        int index = 0;
        index < result.products!.length && index < decoded.prepared.length;
        index++
      ) {
        final Map<String, dynamic>? rawNutrition = decoded.prepared[index];
        if (rawNutrition != null) {
          NutritionalValueResolver.attachPreparedValues(
            result.products![index],
            rawNutrition['nutriments'] as Map<String, dynamic>?,
            preparedPer: rawNutrition['nutrition_data_prepared_per'] as String?,
          );
        }
      }
    }
    _removeImages(result, configuration);
    return result;
  }

  static Future<_DecodedProducts> _decodeProducts(
    final String responseBody,
  ) async {
    final Map<String, dynamic> json = HttpHelper().jsonDecode(
      _replaceQuotes(responseBody),
    );
    final List<dynamic>? rawProducts = json['products'] as List<dynamic>?;
    final List<Map<String, dynamic>?> prepared =
        rawProducts
            ?.map((dynamic item) {
              if (item is! Map<String, dynamic>) {
                return null;
              }
              final Object? rawNutriments = item['nutriments'];
              return <String, dynamic>{
                'nutriments': rawNutriments,
                'nutrition_data_prepared_per':
                    item['nutrition_data_prepared_per'],
              };
            })
            .toList(growable: false) ??
        <Map<String, dynamic>?>[];
    if (rawProducts != null) {
      json['products'] = rawProducts
          .map((dynamic item) {
            if (item is! Map<String, dynamic>) {
              return item;
            }
            final Map<String, dynamic> product = Map<String, dynamic>.of(item);
            final Object? rawNutriments = product['nutriments'];
            if (rawNutriments is Map<String, dynamic>) {
              product['nutriments'] =
                  NutritionalValueResolver.sanitizeAsSoldValues(rawNutriments);
            }
            return product;
          })
          .toList(growable: false);
    }
    final SearchResult result = SearchResult.fromJson(json);
    return _DecodedProducts(result, prepared);
  }

  // TODO(monsieurtanuki): somehow move to/make public in off-dart
  static String _replaceQuotes(String str) {
    const String needle = '&quot;';
    if (!str.contains(needle)) {
      return str;
    }
    return str.replaceAll(needle, r'\"');
  }

  // TODO(monsieurtanuki): somehow move to/make public in off-dart
  static void _removeImages(
    final SearchResult searchResult,
    final AbstractQueryConfiguration configuration,
  ) {
    if (searchResult.products != null) {
      searchResult.products!.asMap().forEach((int index, Product product) {
        ProductHelper.removeImages(product, configuration.language);
      });
    }
  }
}

class _DecodedProducts {
  const _DecodedProducts(this.result, this.prepared);

  final SearchResult result;
  final List<Map<String, dynamic>?> prepared;
}
