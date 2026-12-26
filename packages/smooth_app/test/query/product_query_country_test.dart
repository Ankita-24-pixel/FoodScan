import 'package:flutter_test/flutter_test.dart';
import 'package:openfoodfacts/openfoodfacts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:foodscan/data_models/preferences/user_preferences.dart';
import 'package:foodscan/query/product_query.dart';

void main() {
  test('first-time initialization defaults to India and persists it', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final UserPreferences preferences =
        await UserPreferences.getUserPreferences();

    await ProductQuery.initCountry(preferences);

    expect(ProductQuery.getCountry(), OpenFoodFactsCountry.INDIA);
    expect(preferences.userCountryCode?.toLowerCase(), 'in');

    await ProductQuery.setCountry(preferences, 'us');
    expect(ProductQuery.getCountry(), OpenFoodFactsCountry.USA);
    expect(preferences.userCountryCode?.toLowerCase(), 'us');

    await ProductQuery.initCountry(preferences);
    expect(preferences.userCountryCode?.toLowerCase(), 'us');
    expect(ProductQuery.getCountry(), OpenFoodFactsCountry.USA);
  });
}
