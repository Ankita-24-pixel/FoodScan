import 'package:openfoodfacts/openfoodfacts.dart';
import 'package:foodscan/database/local_database.dart';

/// Robotoff questions helper.
abstract class QuestionsQuery {
  const QuestionsQuery();

  Future<List<RobotoffQuestion>> getQuestions(
    final LocalDatabase localDatabase,
    final int count,
  );
}
