import 'package:flutter_test/flutter_test.dart';

import 'package:cuddly_waffle/models/focus_streak.dart';

void main() {
  group('UsagePattern storage format', () {
    test('keeps sub-minute durations instead of storing 0', () {
      final pattern = UsagePattern(
        appName: 'Safari',
        detectedAt: DateTime(2026, 12, 22, 10, 4, 17),
        type: PatternType.procrastination,
        duration: const Duration(seconds: 45),
        frequency: 9,
        confidence: 0.7,
        description: 'test',
      );

      final restored = UsagePattern.fromJson(pattern.toJson());
      expect(restored.duration, const Duration(seconds: 45));
      expect(restored.appName, 'Safari');
      expect(restored.type, PatternType.procrastination);
    });

    test('still reads old records that hold whole minutes', () {
      final old = UsagePattern.fromJson({
        'appName': 'Google Chrome',
        'detectedAt': DateTime(2026, 11, 2, 14, 30).millisecondsSinceEpoch,
        'type': 'procrastination',
        'duration': 3,
        'frequency': 1300,
        'confidence': 0.7,
        'description': 'written by an older version',
      });

      expect(old.duration, const Duration(minutes: 3));
      expect(old.frequency, 1300);
    });
  });

  group('FocusStreak storage format', () {
    test('keeps seconds across a round trip', () {
      final streak = FocusStreak(
        date: DateTime(2026, 12, 22),
        currentStreak: 2,
        longestStreak: 3,
        totalFocusTime: const Duration(minutes: 51, seconds: 13),
        sessionsCompleted: 2,
        averageProductivity: 0.78,
      );

      final restored = FocusStreak.fromJson(streak.toJson());
      expect(restored.totalFocusTime, const Duration(minutes: 51, seconds: 13));
      expect(restored.currentStreak, 2);
      expect(restored.sessionsCompleted, 2);
      expect(restored.averageProductivity, closeTo(0.78, 0.0001));
    });

    test('still reads old records that hold whole minutes', () {
      final old = FocusStreak.fromJson({
        'date': DateTime(2026, 11, 2).millisecondsSinceEpoch,
        'currentStreak': 29,
        'longestStreak': 29,
        'totalFocusTime': 422,
        'sessionsCompleted': 1,
        'averageProductivity': 0.8,
      });

      expect(old.totalFocusTime, const Duration(minutes: 422));
      expect(old.currentStreak, 29);
    });
  });

  group('FocusSession storage format', () {
    test('keeps seconds of focus and pause time across a round trip', () {
      final session = FocusSession(
        id: 'session_1',
        type: FocusType.pomodoro,
        state: FocusSessionState.completed,
        startTime: DateTime(2026, 12, 22, 9, 3, 12),
        endTime: DateTime(2026, 12, 22, 9, 30, 40),
        targetDuration: const Duration(minutes: 25),
        actualFocusTime: const Duration(minutes: 25, seconds: 43),
        pausedDuration: const Duration(minutes: 1, seconds: 45),
        productivityScore: 82.0,
      );

      final restored = FocusSession.fromJson(session.toJson());
      expect(restored.actualFocusTime, const Duration(minutes: 25, seconds: 43));
      expect(restored.pausedDuration, const Duration(minutes: 1, seconds: 45));
      expect(restored.targetDuration, const Duration(minutes: 25));
      expect(restored.state, FocusSessionState.completed);
    });

    test('still reads old records that hold whole minutes', () {
      final old = FocusSession.fromJson({
        'id': 'session_old',
        'type': 'deepWork',
        'state': 'completed',
        'startTime': DateTime(2026, 11, 2, 9, 0).millisecondsSinceEpoch,
        'endTime': DateTime(2026, 11, 2, 11, 0).millisecondsSinceEpoch,
        'targetDuration': 120,
        'allowedApps': [],
        'blockedApps': [],
        'distractionCount': 0,
        'actualFocusTime': 118,
        'pausedDuration': 2,
        'productivityScore': 85.0,
        'goal': null,
        'achievements': [],
        'pomodoroPhase': null,
        'pomodoroRound': 0,
      });

      expect(old.actualFocusTime, const Duration(minutes: 118));
      expect(old.pausedDuration, const Duration(minutes: 2));
      expect(old.isCompleted, isTrue);
    });
  });

  group('deep focus detection threshold', () {
    ContextData context(Duration inApp, int switches) => ContextData(
          timestamp: DateTime(2026, 12, 22, 10, 0),
          currentApp: 'Xcode',
          sessionDuration: inApp,
          appSwitchCount: switches,
          isWorkHours: true,
          isWeekend: false,
        );

    test('needs a full 25 minutes in one app, not the reduced test value', () {
      expect(context(const Duration(minutes: 2, seconds: 10), 0).isInDeepFocus,
          isFalse);
      expect(context(const Duration(minutes: 24, seconds: 59), 1).isInDeepFocus,
          isFalse);
      expect(context(const Duration(minutes: 25, seconds: 1), 2).isInDeepFocus,
          isTrue);
      expect(context(const Duration(minutes: 40), 3).isInDeepFocus, isFalse);
    });
  });
}
