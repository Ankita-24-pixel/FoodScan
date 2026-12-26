import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:foodscan/data_models/fetched_product.dart';
import 'package:foodscan/data_models/preferences/user_preferences.dart';
import 'package:foodscan/database/dao_string_list.dart';
import 'package:foodscan/database/local_database.dart';
import 'package:foodscan/helpers/analytics_helper.dart';
import 'package:foodscan/helpers/barcode_utils.dart';
import 'package:foodscan/helpers/provider_helper.dart';
import 'package:foodscan/helpers/string_extension.dart';
import 'package:foodscan/l10n/app_localizations.dart';
import 'package:foodscan/pages/navigator/app_navigator.dart';
import 'package:foodscan/pages/product/common/product_dialog_helper.dart';
import 'package:foodscan/pages/product/common/product_query_page_helper.dart';
import 'package:foodscan/pages/product/common/search_helper.dart';
import 'package:foodscan/pages/search/product_type_search_selector.dart';
import 'package:foodscan/query/keywords_product_query.dart';

/// Search helper dedicated to product search.
class SearchProductHelper extends SearchHelper {
  SearchProductHelper();

  @override
  String get historyKey => DaoStringList.keySearchProductHistory;

  @override
  String getHintText(final AppLocalizations appLocalizations) =>
      appLocalizations.search;

  @override
  String getHelpText(final AppLocalizations appLocalizations) =>
      appLocalizations.search_product_help;

  @override
  Widget? getLeadingWidget(_) => const ProductTypeSearchSelector();

  @override
  void search(
    BuildContext context,
    String query, {
    required SearchQueryCallback searchQueryCallback,
  }) {
    query = query.trim();
    if (query.isEmpty) {
      return;
    } else if (query.removeSpaces().hasOnlyDigits()) {
      // This maybe a barcode => remove spaces within the string
      query = query.removeSpaces();
    }

    final LocalDatabase localDatabase = context.read<LocalDatabase>();
    addQuery(localDatabase, query);

    if (query.isBarcode) {
      _onSubmittedBarcode(
        query,
        context,
        localDatabase,
        // TODO(monsieurtanuki): we should use searchQueryCallback here too, shouldn't we?
      );
    } else {
      _onSubmittedText(query, context, localDatabase);
    }
  }

  // used to be in now defunct `ChoosePage`
  Future<void> _onSubmittedBarcode(
    final String value,
    final BuildContext context,
    final LocalDatabase localDatabase,
  ) async {
    final ProductDialogHelper productDialogHelper = ProductDialogHelper(
      barcode: value,
      context: context,
      localDatabase: localDatabase,
    );
    final FetchedProduct fetchedProduct = await productDialogHelper
        .openBestChoice();
    if (fetchedProduct.status == FetchedProductStatus.ok &&
        fetchedProduct.isValid) {
      // TODO(monsieurtanuki): add OxF to Matomo data?
      AnalyticsHelper.trackSearch(
        search: value,
        searchCategory: 'barcode',
        searchCount: 1,
      );
      if (context.mounted) {
        AppNavigator.of(context).push(
          AppRoutes.PRODUCT(
            fetchedProduct.product!.barcode!,
            heroTag: 'search_${fetchedProduct.product!.barcode!}',
          ),
          extra: fetchedProduct.product,
        );
      }
    } else {
      AnalyticsHelper.trackSearch(
        search: value,
        searchCategory: 'barcode',
        searchCount: 0,
      );
      productDialogHelper.openError(fetchedProduct);
    }
  }

  Future<void> _onSubmittedText(
    final String value,
    final BuildContext context,
    final LocalDatabase localDatabase,
  ) async {
    final List<String> unwantedIngredients =
        (await UserPreferences.getUserPreferences())
            .getUnwantedIngredientTags();

    if (!context.mounted) {
      return;
    }

    emit(
      SearchQuery(
        search: value,
        widget: await ProductQueryPageHelper.getBestChoiceWidget(
          name: value,
          localDatabase: localDatabase,
          productQuery: KeywordsProductQuery(
            value,
            productType:
                UserPreferences.getUserPreferencesSync().latestProductType,
            unwantedIngredients: unwantedIngredients,
          ),
          context: context,
          editableAppBarTitle: false,
        ),
      ),
    );
  }
}
