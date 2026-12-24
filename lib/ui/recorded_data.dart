import 'dart:async';
import '../services/awareness_service.dart';
import '../services/background_apps_service.dart';
import '../services/calendar_service.dart';
import '../services/focus_session_service.dart';
import '../services/input_activity_service.dart';
import '../services/macos_app_tracker.dart';
import '../services/mindfulness_service.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../services/volume_service.dart';
import 'focus_controller.dart';

/// Everything the app has recorded, as opposed to what the user has set:
/// groups, limits, reminders and settings.
abstract final class RecordedData {
  static const List<String> keys = [
    'app_usage_data', // the usage records
    'health_scores_data', // one score per day, with its exact times
    'focus_sessions', // finished and planned focus sessions
    'usage_patterns', // recognised usage patterns
    'prompt_history', // which reminders were shown
    'limit_notices', // which limits were announced today
    ...ofOlderVersions,
  ];

  /// Nothing reads these any more, but they still name apps and times.
  static const List<String> ofOlderVersions = [
    'daily_usage_data', // time per app and day
    'calendar_data', // the days of the old calendar
    'smart_patterns', // what the old insights found
    'behavioral_trends',
    'health_predictions',
    'wellness_sessions', // breaks taken
    'app_category_mappings', // every used app with a guessed category
  ];

  /// Focus streaks are stored under one key per day.
  static const String focusStreakPrefix = 'focus_streak_';

  /// Key presses, mouse clicks and their time are stored under one key per
  /// day as well; see InputActivityService.keyPrefix.
  static const String inputActivityPrefix = InputActivityService.keyPrefix;

  /// Deletes all of it, also what is only in memory: the session in the app in
  /// front, a running focus session and its result. They would be stored again
  /// otherwise.
  ///
  /// Nothing may be loading the day meanwhile; see DayController.whileIdle.
  static Future<void> delete([MacOSAppTracker? tracker]) async {
    final storage = StorageService.instance;
    (tracker ?? MacOSAppTracker.instance).discardOpenSession();
    // Through its queue: a collect or flush under way finishes first, so a
    // day it has read cannot be written back after the delete.
    await InputActivityService.instance.deleteAll();
    FocusSessionService.instance.discardAll();

    // Through their queues, so that a change on its way cannot bring the old
    // list back. Both read the list first. If that fails, the data is damaged,
    // which is no reason to keep it.
    try {
      await storage.updateAppUsage((_) => const []);
    } catch (_) {}
    try {
      await CalendarService.instance.updateHealthScores((_) => const []);
    } catch (_) {}
    for (final key in {...keys, ...await storage.getKeys()}) {
      if (keys.contains(key) ||
          key.startsWith(focusStreakPrefix) ||
          key.startsWith(inputActivityPrefix)) {
        await storage.removeData(key);
      }
    }

    // The background days live as files, not under these keys.
    await BackgroundAppsService.instance.deleteRecorded();
    // So does the last measuring of the Volume tab. Only the measurement
    // goes; deleting recorded data never clears any cache.
    await VolumeService.instance.deleteRecorded();

    await AwarenessService.instance.resetForNewDay();
    await MindfulnessService.instance.resetForNewDay();
    FocusUiController.instance.forgetAll();
    // Old reminders name apps as well. The views do not wait for macOS.
    unawaited(NotificationService.instance.cancelAllNotifications());
  }
}
