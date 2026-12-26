import 'dart:async';
import 'package:openfoodfacts/openfoodfacts.dart';
import 'package:foodscan/database/local_database.dart';
import 'package:foodscan/pages/product/common/product_refresher.dart';
import 'package:foodscan/query/product_query.dart';
import 'package:foodscan/query/questions_query.dart';

/// Robotoff questions helper, for questions about a product.
class ProductQuestionsQuery extends QuestionsQuery {
  ProductQuestionsQuery(this.barcode);

  final String barcode;

  @override
  Future<List<RobotoffQuestion>> getQuestions(
    final LocalDatabase localDatabase,
    final int count,
  ) async {
    final RobotoffQuestionResult result =
        await RobotoffAPIClient.getProductQuestions(
          barcode,
          ProductQuery.getLanguage(),
          count: count,
          uriHelper: ProductQuery.uriRobotoffHelper,
        );
    if (result.questions?.isNotEmpty != true) {
      return <RobotoffQuestion>[];
    }
    await ProductRefresher().silentFetchAndRefresh(
      barcode: barcode,
      localDatabase: localDatabase,
    );
    return result.questions ?? <RobotoffQuestion>[];
  }
}
