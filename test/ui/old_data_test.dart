import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/recorded_data.dart';

import '../support/whole_app.dart';
import 'support/harness.dart';

/// Data as the versions of July 2025 wrote it, opened with this one. The keys
/// and units are written out here instead of using the models, which only know
/// how to write the present form.
void main() {
  setUpAll(loadFonts);

  final storage = StorageService.instance;
  int at(int day, int hour, [int minute = 0]) =>
      DateTime(2027, 2, day, hour, minute).millisecondsSinceEpoch;

  /// Dated by its end; a session over midnight belonged to the next day.
  Map<String, Object?> record(String app, int start, int end) => {
    'appName': app,
    'executablePath': '/Applications/$app.app',
    'startTime': start,
    'endTime': end,
    'duration': end - start,
    'date': end,
  };

  Map<String, Object?> session(
    String id,
    String type,
    String state,
    int start, {
    int? end,
    int? target,
    int minutes = 0,
  }) => {
    'id': id,
    'type': type,
    'state': state,
    'startTime': start,
    'endTime': end,
    'pausedAt': null,
    'targetDuration': target,
    'allowedApps': <String>[],
    'blockedApps': ['Facebook', 'Instagram'],
    'distractionCount': 0,
    'actualFocusTime': minutes,
    'pausedDuration': 3,
    'productivityScore': 100,
    'goal': null,
    'achievements': ['25min_focus'],
    'pomodoroPhase': type == 'pomodoro' ? 'work' : null,
    'pomodoroRound': 1,
  };

  final stored = <String, Object?>{
    'app_usage_data': [
      record('Code', at(2, 23, 10), at(3, 1, 10)),
      record('Safari', at(3, 9), at(3, 9)), // no time at all
      record('Google Chrome', at(9, 10), at(9, 12, 30)),
      record('Code', at(10, 8, 30), at(10, 11)),
      record('Safari', at(10, 11), at(10, 11, 45)),
    ],
    'daily_usage_data': [
      {
        'appName': 'Code',
        'date': at(3, 0),
        'totalDuration': 7200000,
        'sessionCount': 4,
      },
    ],
    'health_scores_data': [
      for (final (day, score) in [(1, 44), (3, 83), (9, 61)])
        {
          'date': at(day, 21, 5),
          'score': score,
          'mood': 'happy',
          'factors': ['High productivity'],
          'totalScreenTime': 5 * 3600000,
          'productiveTime': day == 1 ? 0 : 2 * 3600000,
          'distractingTime': 3600000,
          'appSwitches': 230,
          'adherenceToLimits': 0.75,
        },
    ],
    'app_limits_data': [
      {
        'appName': 'Safari',
        'dailyLimit': 100 * 60000,
        'isEnabled': true,
        'createdAt': at(1, 12),
        'lastModified': null,
      },
    ],
    'focus_sessions': [
      session(
        'a',
        'pomodoro',
        'completed',
        at(10, 8, 40),
        end: at(10, 9, 5),
        target: 25,
        minutes: 25,
      ),
      session('b', 'deepWork', 'cancelled', at(9, 10), end: at(9, 10, 1)),
      session('c', 'study', 'planned', at(10, 17), target: 45),
      // Planned and never started.
      session('d', 'general', 'planned', at(4, 17)),
    ],
    'focus_streak_2027-2-9': {
      'date': at(9, 0),
      'currentStreak': 1,
      'longestStreak': 4,
      'totalFocusTime': 422,
      'sessionsCompleted': 2,
      'averageProductivity': 0.8,
      'achievements': ['first_session'],
    },
    'usage_patterns': [
      {
        'appName': 'Safari',
        'detectedAt': at(9, 20),
        'type': 'doomscrolling',
        'duration': 40,
        'frequency': 3,
        'confidence': 0.8,
        'description': 'Extended usage of Safari',
      },
    ],
    'mindful_rules': [
      {
        'id': 'work_focus',
        'name': 'Work Focus',
        'description': 'Stay focused during work hours',
        'targetApps': ['Safari', 'Chrome'],
        'scheduleType': 'workHours',
        'startTime': '9:0',
        'endTime': '17:0',
        'weekdays': [1, 2, 3, 4, 5],
        'maxLevel': 'reflective',
        'warningThreshold': 15,
        'reflectionThreshold': 30,
        'isEnabled': true,
        'createdAt': at(1, 12),
        'lastTriggered': null,
      },
    ],
    'prompt_history': [
      {
        'ruleId': 'work_focus',
        'level': 'gentle',
        'appName': 'Safari',
        'timestamp': at(9, 16),
      },
    ],
    'smart_patterns': [
      {
        'appName': 'Safari',
        'hours': [10, 11],
      },
    ],
    'behavioral_trends': [
      {
        'metric': 'screenTime',
        'values': [5.0],
      },
    ],
    'wellness_sessions': [
      {'id': 'w', 'startTime': at(9, 15)},
    ],
    'app_category_mappings': {'Safari': 'browsing'},
  };

  testWidgets('opens in every view, and can be deleted', (tester) async {
    final app = await WholeApp.start(
      tester,
      at: DateTime(2027, 2, 10, 11, 50),
      stored: stored,
    );
    final day = app.day;
    expect(day.summary.timeIn(AppGroup.work), const Duration(minutes: 150));
    expect(day.summary.timeIn(AppGroup.distracting).inMinutes, 45);
    expect(day.focusSessions.single.type, FocusType.pomodoro);
    expect(day.planned.upcoming.single.id, 'c');

    // Each day has the score it always had.
    final history = app.shell.today.history!;
    for (final (date, score) in [(1, 44), (3, 83), (9, 61)]) {
      expect(history.of(DateTime(2027, 2, date)).score, score);
    }
    // Known from the score alone; its work is not known, which is not none.
    final first = history.of(DateTime(2027, 2, 1));
    expect(first.total, const Duration(hours: 5));
    expect(first.work, isNull);

    app.shell.openDay(DateTime(2027, 2, 3));
    await app.settle();
    expect(app.day.summary.total, greaterThan(Duration.zero));
    for (final view in ['Tuần', 'Tháng', 'Tập trung', 'App và quy tắc']) {
      await app.go(view);
      expect(tester.takeException(), isNull, reason: view);
    }
    expect(
      find.bySemanticsLabel(RegExp('Giới hạn.*Safari.*1 giờ 40 phút')),
      findsOneWidget,
    );

    await app.tap(find.text('Xoá toàn bộ dữ liệu'));
    await app.tap(find.text('Xoá'));
    final left = await storage.getKeys();
    expect(left.intersection(RecordedData.keys.toSet()), isEmpty);
    expect(left.where((key) => key.startsWith('focus_streak')), isEmpty);
    expect(left, containsAll(['app_limits_data', 'mindful_rules']));
    await app.close();
  });
}
