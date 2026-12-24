import 'dart:async';
import '../models/health_score.dart';
import 'storage_service.dart';

/// Service for managing calendar data and health scores
class CalendarService {
  static CalendarService? _instance;
  static CalendarService get instance => _instance ??= CalendarService._();
  CalendarService._();

  final StorageService _storage = StorageService.instance;

  /// Save health scores
  Future<void> saveHealthScores(List<HealthScore> healthScores) async {
    final jsonList = healthScores.map((score) => score.toJson()).toList();
    await _storage.saveHealthScores(jsonList);
  }

  /// Get health scores
  Future<List<HealthScore>> getHealthScores() async {
    final jsonList = await _storage.getHealthScores();
    return jsonList.map((json) => HealthScore.fromJson(json)).toList();
  }

  Future<void>? _lastChange;

  /// Applies [change] to the stored scores as one read-modify-write, and
  /// writes nothing when it returns null.
  ///
  /// Every change to the stored scores must go through here. Two overlapping
  /// ones, such as today's score and the times of past days, would lose one of
  /// them. The next one waits for [change], so it must not start one itself.
  Future<void> updateHealthScores(
    FutureOr<List<HealthScore>?> Function(List<HealthScore> current) change,
  ) {
    final previous = _lastChange;
    final result = () async {
      // The one before may fail; that is its caller's business.
      if (previous != null) await previous;
      final changed = await change(await getHealthScores());
      if (changed != null) await saveHealthScores(changed);
    }();
    late final Future<void> done;
    done = result.then((_) {}, onError: (_) {}).whenComplete(() {
      if (identical(_lastChange, done)) _lastChange = null;
    });
    _lastChange = done;
    return result;
  }

  /// Add or update health score for a specific date
  Future<void> addOrUpdateHealthScore(HealthScore healthScore) =>
      updateHealthScores((current) => current
        // Remove existing score for the same date
        ..removeWhere((score) =>
            score.date.day == healthScore.date.day &&
            score.date.month == healthScore.date.month &&
            score.date.year == healthScore.date.year)
        ..add(healthScore)
        ..sort((a, b) => a.date.compareTo(b.date)));
}
