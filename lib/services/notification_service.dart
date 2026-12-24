import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../models/app_usage.dart';
import '../ui/menu_bar_strings.dart';
import 'app_clock.dart';
import 'macos_app_tracker.dart';
import 'storage_service.dart';
import 'tray_service.dart';

/// Whether macOS lets the app post notifications. The Apps and rules part
/// can show this and explain how to turn notifications on.
enum NotificationPermission { unknown, granted, denied }

/// One thing to tell the user, before it is decided where it appears.
class AppNotice {
  const AppNotice({
    required this.kind,
    required this.title,
    this.body,
    this.suggestions = const [],
    this.opens = 'day',
    this.duration,
    this.replaces,
  });

  /// 'reminder', 'cue', 'achievement', 'limit', 'plan' or 'session'.
  final String kind;
  final String title;
  final String? body;
  final List<String> suggestions;

  /// The place a click on the macOS notification opens: 'day', 'rules' or
  /// 'focus'.
  final String opens;

  /// How long it stays in the window; null for the usual time.
  final Duration? duration;

  /// Notices with the same key replace each other in Notification Center
  /// instead of piling up: a newer reminder stands in for the older one,
  /// and a passed limit stands in for its 80 percent warning.
  final String? replaces;
}

/// Posts macOS notifications; replaceable in tests.
abstract interface class SystemNotifications {
  /// Prepares the plugin without asking the user for anything. False when
  /// notifications cannot work here at all.
  Future<bool> ensureReady(void Function(String? payload) onTap);

  /// Whether notifications are already allowed, without prompting.
  Future<bool> isEnabled();

  /// Prompts the first time, and comes back silently once the user has
  /// decided before.
  Future<bool> requestPermission();

  Future<void> show(int id, String title, String? body, String payload);

  Future<void> cancelAll();
}

/// Tells the user about reminders, limits, finished sessions and
/// achievements: in the window when it is in front, as a macOS notification
/// otherwise. Never both.
///
/// Until this part, notifications were initialised before runApp with
/// requestAlertPermission set, which prompted at first start, and any
/// platform exception there could kill the app before the window existed;
/// that is why main.dart carried "Skip notification service for now to avoid
/// crash". Now nothing touches the system until the first moment there is
/// something to show, every call is guarded, and refusal only flips
/// [permission], so the app starts and keeps working with or without it.
class NotificationService {
  NotificationService._()
    : _system = _PluginNotifications(),
      _now = AppClock.now,
      _runningUsage = _trackerRunningUsage;

  @visibleForTesting
  NotificationService.forTesting({
    required SystemNotifications system,
    DateTime Function()? now,
    List<AppUsage> Function()? runningUsage,
  }) : _system = system,
       _now = now ?? AppClock.now,
       _runningUsage = runningUsage ?? _noRunningUsage;

  static List<AppUsage> _trackerRunningUsage() =>
      MacOSAppTracker.instance.runningUsage;

  static List<AppUsage> _noRunningUsage() => const [];

  static NotificationService? _instance;
  static NotificationService get instance =>
      _instance ??= NotificationService._();

  /// Puts [service] in the place of the real one; null brings a new real one.
  @visibleForTesting
  static void useForTesting(NotificationService? service) =>
      _instance = service;

  static const Duration checkInterval = Duration(minutes: 1);

  /// Warn once here, and once when the limit is passed.
  static const double nearLimit = 0.8;

  final SystemNotifications _system;
  final DateTime Function() _now;

  /// The session that is still open. Stored records always lag by one
  /// session, which is exactly the one a limit is about.
  final List<AppUsage> Function() _runningUsage;
  final StorageService _storage = StorageService.instance;

  /// Apps and rules shows it.
  final ValueNotifier<NotificationPermission> permission = ValueNotifier(
    NotificationPermission.unknown,
  );

  void Function(AppNotice Function() say)? _showInWindow;
  void Function(String place)? _openPlace;
  bool Function()? _windowInFront;
  Timer? _checkTimer;
  bool _deniedHintPending = false;
  bool _deniedHintShown = false;

  /// The shell hands over its notice corner, its navigation, and what it
  /// knows about the window. [windowInFront] answers from memory: a channel
  /// call at delivery time could come back late or never.
  void attach({
    required void Function(AppNotice Function() say) showInWindow,
    required void Function(String place) openPlace,
    required bool Function() windowInFront,
  }) {
    _showInWindow = showInWindow;
    _openPlace = openPlace;
    _windowInFront = windowInFront;
  }

  void detach() {
    _showInWindow = null;
    _openPlace = null;
    _windowInFront = null;
  }

  /// Watches the daily limits; one check now and one every minute.
  Future<void> startMonitoring() async {
    _checkTimer ??= Timer.periodic(checkInterval, (_) => checkLimits());
    await checkLimits();
  }

  void stopMonitoring() {
    _checkTimer?.cancel();
    _checkTimer = null;
  }

  Future<void> cancelAllNotifications() async {
    try {
      await _system.cancelAll();
    } catch (e) {
      debugPrint('Clearing notifications failed: $e');
    }
  }

  /// In the window when it is in front, as a macOS notification otherwise.
  ///
  /// [say] puts the notice into words. The window asks it again when the
  /// language changes while the notice is on screen.
  Future<void> deliver(AppNotice Function() say) async {
    if (_isWindowInFront()) {
      _showInWindow?.call(say);
      _showDeniedHintIfPending();
      return;
    }
    final shown = await _showSystem(say());
    // Without permission the user still learns why it stayed quiet, the
    // next time the window is in front.
    if (!shown && permission.value == NotificationPermission.denied) {
      _deniedHintPending = true;
    }
  }

  /// A planned session is due to start.
  Future<void> plannedSessionDue({
    required String Function() title,
    String Function()? body,
  }) =>
      deliver(
        () => AppNotice(
          kind: 'plan',
          title: title(),
          body: body?.call(),
          opens: 'focus',
          // An offer needs more time to be noticed than a remark.
          duration: const Duration(seconds: 20),
          replaces: 'plan',
        ),
      );

  /// A session has just finished.
  Future<void> sessionFinished({
    required String Function() title,
    String Function()? body,
  }) =>
      deliver(
        () => AppNotice(
          kind: 'session',
          title: title(),
          body: body?.call(),
          opens: 'focus',
          replaces: 'session',
        ),
      );

  bool _isWindowInFront() {
    try {
      // Without a window attached, its corner is the safe place: it needs
      // no permission and gets lost at worst.
      return _windowInFront?.call() ?? true;
    } catch (e) {
      return true;
    }
  }

  /// Looks whether notifications are allowed, without asking anybody. While
  /// nobody was ever asked, the answer stays unknown.
  Future<void> checkPermission() async {
    try {
      if (!await _system.ensureReady(_onNotificationTapped)) return;
      if (await _system.isEnabled()) {
        permission.value = NotificationPermission.granted;
      } else if (permission.value == NotificationPermission.granted) {
        permission.value = NotificationPermission.denied;
      }
    } catch (e) {
      debugPrint('Reading the notification permission failed: $e');
    }
  }

  /// Asks for permission. macOS shows its question once; after a refusal only
  /// System Settings can change it.
  Future<void> askPermission() async {
    try {
      final allowed =
          await _system.ensureReady(_onNotificationTapped) &&
          (await _system.isEnabled() || await _system.requestPermission());
      permission.value = allowed
          ? NotificationPermission.granted
          : NotificationPermission.denied;
    } catch (e) {
      debugPrint('Asking for notifications failed: $e');
      permission.value = NotificationPermission.denied;
    }
  }

  Future<bool> _showSystem(AppNotice notice) async {
    try {
      if (!await _system.ensureReady(_onNotificationTapped)) {
        permission.value = NotificationPermission.denied;
        return false;
      }
      if (permission.value != NotificationPermission.granted) {
        // Already allowed in an earlier run, or in System Settings since the
        // refusal? Then never prompt again.
        final wasAsked = permission.value == NotificationPermission.denied;
        final enabled =
            await _system.isEnabled() ||
            !wasAsked && await _system.requestPermission();
        permission.value = enabled
            ? NotificationPermission.granted
            : NotificationPermission.denied;
      }
      if (permission.value != NotificationPermission.granted) return false;
      await _system.show(
        _stableId(notice.replaces ?? '${notice.kind}:${notice.title}'),
        notice.title,
        notice.body,
        notice.opens,
      );
      return true;
    } catch (e) {
      debugPrint('macOS notification failed: $e');
      return false;
    }
  }

  /// The same key gives the same id in every run, unlike Object.hash, so a
  /// notification left over from before a restart is replaced too.
  static int _stableId(String key) {
    var hash = 0x811c9dc5;
    for (final unit in key.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  void _onNotificationTapped(String? payload) {
    TrayService.showWindow();
    _openPlace?.call(payload ?? 'day');
  }

  void _showDeniedHintIfPending() {
    if (!_deniedHintPending || _deniedHintShown) return;
    _deniedHintPending = false;
    _deniedHintShown = true;
    _showInWindow?.call(
      () => AppNotice(
        kind: 'achievement', // stands alone and does not replace other notices
        title: MenuBarStrings.notificationsOffTitle,
        body: MenuBarStrings.notificationsOffBody,
        opens: 'rules',
      ),
    );
  }

  /// One notice at 80% of a daily limit and one when it is passed, per app
  /// and day, kept in storage so a restart does not repeat them.
  @visibleForTesting
  Future<void> checkLimits() async {
    try {
      final limits = await _storage.getAppLimits();
      if (limits.isEmpty) return;

      final now = _now();
      final today = DateTime(now.year, now.month, now.day);
      final usedByApp = <String, Duration>{};
      for (final record in [
        ...await _storage.getAppUsage(),
        // The time in the app the user is sitting in right now; without it
        // the warning would come only after the next app switch.
        ..._runningUsage(),
      ]) {
        final date = record.date;
        if (DateTime(date.year, date.month, date.day) != today) continue;
        usedByApp[record.appName] =
            (usedByApp[record.appName] ?? Duration.zero) + record.duration;
      }

      final state = await _loadLimitState(today);
      var changed = false;
      for (final limit in limits) {
        if (!limit.isEnabled || limit.dailyLimit <= Duration.zero) continue;
        final used = usedByApp[limit.appName] ?? Duration.zero;
        final share =
            used.inMilliseconds / limit.dailyLimit.inMilliseconds;
        final before = state[limit.appName];
        if (share >= 1 && before != 'over') {
          state[limit.appName] = 'over';
          changed = true;
          await deliver(
            () => AppNotice(
              kind: 'limit',
              title: MenuBarStrings.limitOverTitle(limit.appName),
              body: MenuBarStrings.limitOverBody(used - limit.dailyLimit),
              opens: 'rules',
              replaces: 'limit:${limit.appName}',
            ),
          );
        } else if (share >= nearLimit && share < 1 && before == null) {
          state[limit.appName] = 'warned';
          changed = true;
          await deliver(
            () => AppNotice(
              kind: 'limit',
              title: MenuBarStrings.limitNearTitle(limit.appName),
              body: MenuBarStrings.limitNearBody(limit.dailyLimit - used),
              opens: 'rules',
              replaces: 'limit:${limit.appName}',
            ),
          );
        }
      }
      if (changed) await _saveLimitState(today, state);
    } catch (e) {
      debugPrint('Limit check failed: $e');
    }
  }

  static const String _limitStateKey = 'limit_notices';

  Future<Map<String, String>> _loadLimitState(DateTime today) async {
    final raw = await _storage.getData(_limitStateKey);
    if (raw is Map &&
        raw['day'] == today.toIso8601String() &&
        raw['apps'] is Map) {
      return Map<String, String>.from(raw['apps'] as Map);
    }
    return {};
  }

  Future<void> _saveLimitState(DateTime today, Map<String, String> state) =>
      _storage.saveData(_limitStateKey, {
        'day': today.toIso8601String(),
        'apps': state,
      });

}

/// The real plugin, touched as late as possible: nothing here runs before
/// the first notification is about to be shown.
class _PluginNotifications implements SystemNotifications {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  MacOSFlutterLocalNotificationsPlugin? get _macos => _plugin
      .resolvePlatformSpecificImplementation<
        MacOSFlutterLocalNotificationsPlugin
      >();

  @override
  Future<bool> ensureReady(void Function(String?) onTap) async {
    if (_ready) return true;
    final ok = await _plugin.initialize(
      const InitializationSettings(
        // Permission is a separate, deliberate step in requestPermission.
        macOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) => onTap(response.payload),
    );
    return _ready = ok ?? false;
  }

  @override
  Future<bool> isEnabled() async =>
      (await _macos?.checkPermissions())?.isEnabled ?? false;

  @override
  Future<bool> requestPermission() async =>
      await _macos?.requestPermissions(alert: true, sound: true) ?? false;

  @override
  Future<void> show(int id, String title, String? body, String payload) =>
      _plugin.show(
        id,
        title,
        body,
        const NotificationDetails(
          macOS: DarwinNotificationDetails(
            presentAlert: true,
            presentSound: false,
            presentBadge: false,
          ),
        ),
        payload: payload,
      );

  @override
  Future<void> cancelAll() => _plugin.cancelAll();
}
