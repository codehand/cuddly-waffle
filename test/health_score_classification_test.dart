import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/models/health_score.dart';
import 'package:cuddly_waffle/services/app_classification_service.dart';
import 'package:cuddly_waffle/services/calendar_service.dart';
import 'package:cuddly_waffle/services/health_score_service.dart';
import 'package:cuddly_waffle/services/storage_service.dart';

import 'support/storage.dart';

/// Tests for issue #9: common work apps count as productive and the user can
/// reclassify apps.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final service = HealthScoreService.instance;
  final classifications = AppClassificationService.instance;

  DailyAppUsage usage(String appName, DateTime date, Duration duration,
      {int sessions = 1}) {
    return DailyAppUsage(
      appName: appName,
      date: date,
      totalDuration: duration,
      sessionCount: sessions,
    );
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    // StorageService caches its SharedPreferences instance across tests, so
    // reset through the service rather than relying on fresh mock values.
    await clearStorage();
    await StorageService.instance.removeData('app_classification_overrides');
  });

  group('default classification', () {
    test('work apps from the issue are productive by default', () {
      for (final appName in [
        'iTerm2',
        'Visual Studio Code',
        'Code',
        'Code - Insiders',
        'Cursor',
        'Postman',
        'TablePlus',
        'IntelliJ IDEA',
        'PyCharm',
        'DataGrip',
        'Xcode',
        'NoSQLBooster for MongoDB',
        'OrbStack',
        'Docker',
        'Docker Desktop',
      ]) {
        expect(
          HealthScoreService.defaultClassification(appName),
          AppClassification.productive,
          reason: '$appName should be productive by default',
        );
      }
    });

    test('short names never match as substrings', () {
      // "Code" must not drag in unrelated apps that merely contain it.
      expect(HealthScoreService.defaultClassification('Codea'),
          AppClassification.neutral);
      expect(HealthScoreService.defaultClassification('Barcode Buddy'),
          AppClassification.neutral);
      expect(HealthScoreService.defaultClassification('Decode'),
          AppClassification.neutral);
    });

    test('generic words match only as the full app name', () {
      // Ordinary words in longer names belong to unrelated apps.
      expect(HealthScoreService.defaultClassification('Tower Defense'),
          AppClassification.neutral);
      expect(HealthScoreService.defaultClassification('Night Rider'),
          AppClassification.neutral);
      expect(HealthScoreService.defaultClassification('Code Vein'),
          AppClassification.neutral);
      expect(HealthScoreService.defaultClassification('Warp Speed Racing'),
          AppClassification.neutral);
      expect(HealthScoreService.defaultClassification('Terminal Velocity'),
          AppClassification.neutral);
      // The tools themselves still match by their exact name.
      expect(HealthScoreService.defaultClassification('Tower'),
          AppClassification.productive);
      expect(HealthScoreService.defaultClassification('Rider'),
          AppClassification.productive);
      expect(HealthScoreService.defaultClassification('Code'),
          AppClassification.productive);
      expect(HealthScoreService.defaultClassification('Warp'),
          AppClassification.productive);
    });

    test('Orca and Claude are productive, by their full name only', () {
      for (final app in ['Orca', 'Claude', 'claude']) {
        expect(
          HealthScoreService.defaultClassification(app),
          AppClassification.productive,
          reason: app,
        );
      }
      for (final app in ['Orca Slicer', 'Claude Monet Wallpapers', 'Orcas']) {
        expect(
          HealthScoreService.defaultClassification(app),
          AppClassification.neutral,
          reason: app,
        );
      }
    });

    test('distinctive names still match as whole words', () {
      expect(HealthScoreService.defaultClassification('IntelliJ IDEA CE'),
          AppClassification.productive);
      expect(
          HealthScoreService.defaultClassification('NoSQLBooster for MongoDB'),
          AppClassification.productive);
      expect(HealthScoreService.defaultClassification('Google Chrome'),
          AppClassification.distracting);
    });

    test('unknown apps stay neutral', () {
      expect(HealthScoreService.defaultClassification('Some Unknown App'),
          AppClassification.neutral);
    });
  });

  group('productive time in the health score', () {
    test('time in work apps is counted as productive, ordinary data intact',
        () async {
      final date = DateTime(2026, 12, 18);
      // A realistic work day: uneven durations and session counts.
      final dailyUsage = [
        usage('Code', date, const Duration(minutes: 187), sessions: 9),
        usage('iTerm2', date, const Duration(minutes: 92), sessions: 14),
        usage('Code - Insiders', date, const Duration(minutes: 33),
            sessions: 3),
        usage('Postman', date, const Duration(minutes: 26), sessions: 5),
        usage('Cursor', date, const Duration(minutes: 41), sessions: 2),
        usage('Activity Monitor', date, const Duration(minutes: 14),
            sessions: 4),
        usage('YouTube', date, const Duration(minutes: 58), sessions: 6),
      ];

      final score = await service.calculateHealthScore(date, dailyUsage);

      expect(
        score.productiveTime,
        const Duration(minutes: 187 + 92 + 33 + 26 + 41),
      );
      expect(score.distractingTime, const Duration(minutes: 58));
      expect(
        score.totalScreenTime,
        const Duration(minutes: 187 + 92 + 33 + 26 + 41 + 14 + 58),
      );
    });
  });

  group('user overrides', () {
    test('the user choice wins over the default lists', () async {
      await classifications.setOverride(
          'YouTube', AppClassification.productive);
      await classifications.setOverride(
          'Xcode', AppClassification.distracting);
      await classifications.setOverride(
          'Figma', AppClassification.productive);

      final date = DateTime(2026, 12, 19);
      final dailyUsage = [
        usage('YouTube', date, const Duration(minutes: 73), sessions: 5),
        usage('Xcode', date, const Duration(minutes: 118), sessions: 7),
        usage('Figma', date, const Duration(minutes: 37), sessions: 2),
      ];

      final score = await service.calculateHealthScore(date, dailyUsage);

      expect(score.productiveTime, const Duration(minutes: 73 + 37));
      expect(score.distractingTime, const Duration(minutes: 118));
    });

    test('overrides survive a reload from storage', () async {
      await classifications.setOverride(
          'iTerm2', AppClassification.distracting);
      await classifications.setOverride(
          'Figma', AppClassification.productive);

      final reloaded = await classifications.getOverrides();
      expect(reloaded['iTerm2'], AppClassification.distracting);
      expect(reloaded['Figma'], AppClassification.productive);
    });
  });

  group('a change applies on the next calculation only', () {
    test('new calculations use the new classification', () async {
      final date = DateTime(2026, 12, 20);
      final dailyUsage = [
        usage('Slack', date, const Duration(minutes: 134), sessions: 11),
        usage('Code', date, const Duration(minutes: 47), sessions: 3),
      ];

      final before = await service.calculateHealthScore(date, dailyUsage);
      expect(before.distractingTime, const Duration(minutes: 134));

      await classifications.setOverride('Slack', AppClassification.neutral);

      final after = await service.calculateHealthScore(date, dailyUsage);
      expect(after.distractingTime, Duration.zero);
      expect(after.productiveTime, const Duration(minutes: 47));
    });

    test('stored scores for past days are not rewritten', () async {
      final calendar = CalendarService.instance;
      final yesterday = DateTime(2026, 12, 21);
      final storedYesterday = HealthScore(
        date: yesterday,
        score: 62,
        mood: 'content',
        factors: const ['Normal usage patterns'],
        totalScreenTime: const Duration(minutes: 211),
        productiveTime: const Duration(minutes: 38),
        distractingTime: const Duration(minutes: 97),
        appSwitches: 23,
        adherenceToLimits: 0.75,
      );
      await calendar.addOrUpdateHealthScore(storedYesterday);

      // The user reclassifies an app afterwards.
      await classifications.setOverride(
          'YouTube', AppClassification.productive);

      // A new calculation for today uses the override...
      final today = DateTime(2026, 12, 22);
      final todayScore = await service.calculateHealthScore(today, [
        usage('YouTube', today, const Duration(minutes: 51), sessions: 4),
      ]);
      await calendar.addOrUpdateHealthScore(todayScore);
      expect(todayScore.productiveTime, const Duration(minutes: 51));

      // ...while yesterday's stored record keeps its old values.
      final reloaded = await storedScoreOf(yesterday);
      expect(reloaded, isNotNull);
      expect(reloaded!.score, 62);
      expect(reloaded.productiveTime, const Duration(minutes: 38));
      expect(reloaded.distractingTime, const Duration(minutes: 97));
      expect(reloaded.appSwitches, 23);
    });
  });
}
