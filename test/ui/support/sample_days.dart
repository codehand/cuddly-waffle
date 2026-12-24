import 'dart:math';
import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/services/app_classification_service.dart';
import 'package:cuddly_waffle/services/health_score_service.dart';
import 'package:cuddly_waffle/ui/day_model.dart';

/// Made-up usage in the shape of a working day: hundreds of records, half of
/// them short, with bursts of switching between apps, a lunch break and
/// shorter breaks. The same seed always gives the same day.
List<AppUsage> sampleDay(
  DateTime day, {
  required int seed,
  required int count,
  double from = 8.2,
  double to = 17.6,
  List<AppUsage> evening = const [],
}) {
  final random = Random(seed);
  final midnight = DateTime(day.year, day.month, day.day);
  DateTime at(double hour) =>
      midnight.add(Duration(milliseconds: (hour * 3600000).round()));

  // First the shape of the day: which kind of activity goes on when.
  final lunch = 11.9 + random.nextDouble() * 0.3;
  final afterLunch = lunch + 1.0 + random.nextDouble() * 0.3;

  // Then the lengths. Half are short; the rest is spread widely, with a few
  // long stretches, and everything is scaled to fill the day.
  final lengths = [
    for (var i = 0; i < count; i++)
      i < count * 0.52
          ? 5.0 + random.nextDouble() * 24
          : 31 + pow(random.nextDouble(), 5) * 1500,
  ]..shuffle(random);
  final available = ((lunch - from) + (to - afterLunch)) * 3600 * 0.93;
  final longTotal = lengths.where((l) => l > 30).fold(0.0, (a, b) => a + b);
  final shortTotal = lengths.where((l) => l <= 30).fold(0.0, (a, b) => a + b);
  final scale = (available - shortTotal) / longTotal;

  final records = <AppUsage>[];
  var time = at(from);
  var hadLunch = false;
  var mood = AppGroup.work;
  var moodEnds = time;
  var app = '';
  for (var length in lengths) {
    if (length > 30) length = max(31, length * scale);
    if (!hadLunch && !time.isBefore(at(lunch))) {
      time = at(afterLunch);
      hadLunch = true;
    }
    if (!time.isBefore(moodEnds)) {
      final roll = random.nextDouble();
      mood = roll < 0.62
          ? AppGroup.work
          : roll < 0.85
          ? AppGroup.distracting
          : AppGroup.other;
      moodEnds = time.add(Duration(minutes: 6 + random.nextInt(40)));
      if (random.nextDouble() < 0.12) {
        time = time.add(Duration(minutes: 4 + random.nextInt(9)));
      }
    }
    app = _pickApp(random, mood, app);
    final end = time.add(Duration(milliseconds: (length * 1000).round()));
    records.add(usage(app, time, end));
    time = end;
  }
  return [...records, ...evening];
}

AppUsage usage(String app, DateTime start, DateTime end) => AppUsage(
  appName: app,
  executablePath: '/Applications/$app.app',
  startTime: start,
  endTime: end,
  duration: end.difference(start),
  date: start,
);

String _pickApp(Random random, AppGroup mood, String previous) {
  const apps = {
    AppGroup.work: [
      'Orca', 'Orca', 'Orca', 'Orca', 'Claude', 'Claude', 'Code', 'Terminal', //
      'Postman', 'NoSQLBooster for MongoDB', 'Finder', 'Notes',
    ],
    AppGroup.distracting: [
      'Google Chrome', 'Google Chrome', 'Google Chrome', 'Safari', 'Slack', //
      'Telegram', 'Spotify',
    ],
    AppGroup.other: [
      'Signal', 'Signal', 'Signal', 'Zalo', 'Preview', 'brainrot', //
      'System Settings', 'AcmeMac', 'Activity Monitor',
      'Adobe Photoshop Lightroom Classic (Beta)',
    ],
  };
  while (true) {
    // People jump to something else in the middle of anything.
    final group = random.nextDouble() < 0.78
        ? mood
        : AppGroup.values[random.nextInt(3)];
    final options = apps[group]!;
    final app = options[random.nextInt(options.length)];
    if (app != previous) return app;
  }
}

/// The groups from the built-in lists, as for a user without own choices.
AppGroup defaultGroup(String appName) =>
    switch (HealthScoreService.defaultClassification(appName)) {
      AppClassification.productive => AppGroup.work,
      AppClassification.distracting => AppGroup.distracting,
      AppClassification.neutral => AppGroup.other,
    };

/// Wednesday, the day in the design.
final DateTime sampleDate = DateTime(2026, 12, 23);

/// About 210 records, until now at 15:20.
List<AppUsage> normalDay() =>
    sampleDay(sampleDate, seed: 7, count: 210, to: 15.33);

/// A very busy day, with 441 records.
List<AppUsage> busyDay() =>
    sampleDay(sampleDate, seed: 21, count: 441, from: 7.6, to: 18.9);

/// A day with use until 23:30.
List<AppUsage> lateDay() => sampleDay(
  sampleDate,
  seed: 5,
  count: 300,
  from: 8.9,
  to: 18.2,
  evening:
      [
            for (final record in sampleDay(
              sampleDate,
              seed: 11,
              count: 80,
              from: 9.5,
              to: 13.5,
            ))
              // The morning of another day, moved to the evening.
              if (record.startTime.hour < 12)
                usage(
                  record.appName,
                  record.startTime.add(const Duration(hours: 11, minutes: 32)),
                  record.endTime.add(const Duration(hours: 11, minutes: 32)),
                ),
          ]
          .where(
            (record) => record.endTime.isBefore(DateTime(2026, 12, 23, 23, 30)),
          )
          .toList(),
);
