import 'dart:math';
import 'package:cuddly_waffle/models/app_usage.dart';
import 'package:cuddly_waffle/models/input_activity.dart';
import 'package:cuddly_waffle/ui/day_model.dart';

/// Keyboard and mouse figures that fit [records]: typing-heavy in work apps,
/// scrolling-heavy in distracting ones. The same records give the same day.
DayInput sampleInput(List<AppUsage> records, {required GroupOf groupOf}) {
  final random = Random(42);
  final apps = <String, Map<int, InputTotals>>{};
  for (final record in records) {
    final group = groupOf(record.appName);
    final typingShare = switch (group) {
      AppGroup.work => 0.35 + random.nextDouble() * 0.3,
      AppGroup.distracting => 0.05 + random.nextDouble() * 0.1,
      AppGroup.other => 0.1 + random.nextDouble() * 0.2,
    };
    final mouseShare = switch (group) {
      AppGroup.work => 0.2 + random.nextDouble() * 0.2,
      AppGroup.distracting => 0.5 + random.nextDouble() * 0.3,
      AppGroup.other => 0.25 + random.nextDouble() * 0.2,
    };
    var cursor = record.startTime;
    while (cursor.isBefore(record.endTime)) {
      final day = startOfDay(cursor);
      final index =
          cursor.difference(day).inMicroseconds ~/
          inputBlockLength.inMicroseconds;
      final blockEnd = day.add(inputBlockLength * (index + 1));
      final end = blockEnd.isBefore(record.endTime) ? blockEnd : record.endTime;
      final seconds = end.difference(cursor).inSeconds;
      final keyboard = (seconds * typingShare).round();
      final mouse = (seconds * mouseShare).round();
      final blocks = apps.putIfAbsent(record.appName, () => {});
      blocks[index] =
          (blocks[index] ?? InputTotals.zero) +
          InputTotals(
            keyPresses: (keyboard * (1.5 + random.nextDouble() * 2)).round(),
            mouseClicks: (mouse * (0.1 + random.nextDouble() * 0.2)).round(),
            keyboardTime: Duration(seconds: keyboard),
            mouseTime: Duration(seconds: mouse),
          );
      cursor = end;
    }
  }
  final day = records.isEmpty ? DateTime(2026, 12, 23) : records.first.date;
  return DayInput(startOfDay(day), apps);
}
