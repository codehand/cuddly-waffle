import 'package:cuddly_waffle/models/health_score.dart';
import 'package:cuddly_waffle/services/calendar_service.dart';
import 'package:cuddly_waffle/services/storage_service.dart';

/// Empties the in-memory store. StorageService keeps its store across tests,
/// so new mock values alone do not reach it.
Future<void> clearStorage() async {
  final storage = StorageService.instance;
  for (final key in {...await storage.getKeys()}) {
    await storage.removeData(key);
  }
}

/// The stored score of the day of [date], or null.
Future<HealthScore?> storedScoreOf(DateTime date) async {
  for (final score in await CalendarService.instance.getHealthScores()) {
    if (score.date.year == date.year &&
        score.date.month == date.month &&
        score.date.day == date.day) {
      return score;
    }
  }
  return null;
}
