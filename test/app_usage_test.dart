import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/models/app_usage.dart';

void main() {
  group('App Usage Model Tests', () {
    test('AppUsage model creation and JSON conversion', () {
      final startTime = DateTime.now();
      final endTime = startTime.add(const Duration(minutes: 30));
      final duration = endTime.difference(startTime);

      final usage = AppUsage(
        appName: 'Chrome',
        executablePath: 'C:\\Program Files\\Chrome\\chrome.exe',
        startTime: startTime,
        endTime: endTime,
        duration: duration,
        date: startTime,
      );

      expect(usage.appName, 'Chrome');
      expect(usage.duration.inMinutes, 30);

      // Test JSON conversion
      final json = usage.toJson();
      final fromJson = AppUsage.fromJson(json);

      expect(fromJson.appName, usage.appName);
      expect(fromJson.duration.inMinutes, usage.duration.inMinutes);
    });
  });
}
