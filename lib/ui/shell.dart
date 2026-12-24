import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import '../services/awareness_service.dart';
import '../services/background_apps_service.dart';
import '../services/daily_reset_service.dart';
import '../services/focus_session_service.dart';
import '../services/macos_app_tracker.dart';
import '../services/menu_bar_service.dart';
import '../services/mindfulness_service.dart';
import '../services/notification_service.dart';
import '../services/tray_service.dart';
import '../services/ui_health_monitor_service.dart';
import 'announcer.dart';
import 'day_controller.dart';
import 'focus_controller.dart';
import 'notices.dart';
import 'places.dart';
import 'shell_header.dart';

/// What a view can ask of the window around it: `AppShell.of(context)`.
abstract interface class ShellAccess {
  /// Today's data, kept up to date whichever view is open.
  DayController get today;

  /// Messages in the corner, above every view.
  NoticeController get notices;

  /// Opens another place. The Day view opens with today.
  void go(AppPlace place);

  /// Opens the Day view with [day].
  void openDay(DateTime day);

  /// Set to true while a focus session fills the window: the header turns
  /// dark and hides its controls. Leaving the focus place shows them again.
  ValueNotifier<bool> get sessionMode;
}

/// The window: header, the open place, and notices above it.
///
/// It also runs the services that record use and trigger reminders, for as
/// long as the app is open. Closing the window only hides it.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  static ShellAccess of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ShellScope>()!.shell;

  /// Null outside the shell, as in widget tests of a single view.
  static ShellAccess? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ShellScope>()?.shell;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _ShellScope extends InheritedWidget {
  const _ShellScope({required this.shell, required super.child});

  final ShellAccess shell;

  @override
  bool updateShouldNotify(_ShellScope oldWidget) => shell != oldWidget.shell;
}

class _AppShellState extends State<AppShell>
    with WidgetsBindingObserver, WindowListener
    implements ShellAccess {
  final MacOSAppTracker _tracker = MacOSAppTracker.instance;
  final MindfulnessService _mindfulness = MindfulnessService.instance;
  final AwarenessService _awareness = AwarenessService.instance;
  final DailyResetService _dailyReset = DailyResetService.instance;
  final UIHealthMonitorService _healthMonitor = UIHealthMonitorService.instance;

  @override
  final DayController today = DayController();
  @override
  final NoticeController notices = NoticeController();
  @override
  final ValueNotifier<bool> sessionMode = ValueNotifier(false);

  late final Announcer _announcer = Announcer(
    onSessionsChanged: today.refresh,
    isShowingResult: () => _windowInFront && _place == AppPlace.focus,
  );

  AppPlace _place = AppPlace.day;
  final Set<AppPlace> _visited = {AppPlace.day};
  bool _isFullScreen = false;

  /// Kept from lifecycle and window events, so that notification routing
  /// never has to ask the platform and wait.
  bool _windowInFront = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb) windowManager.addListener(this);
    FocusUiController.instance.addListener(_syncSessionMode);
    NotificationService.instance.attach(
      showInWindow: (say) => notices.show(() => noticeInWindow(say())),
      openPlace: _goByName,
      windowInFront: () => _windowInFront,
    );
    MenuBarService.instance.attach(today);
    _dailyReset.beforeReset = today.saveExactTimes;
    _announcer.connect();
    _startServices();
  }

  /// The header is dark exactly while the focus place shows a session.
  void _syncSessionMode() {
    sessionMode.value =
        _place == AppPlace.focus && FocusUiController.instance.isInSession;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (!kIsWeb) windowManager.removeListener(this);
    FocusUiController.instance.removeListener(_syncSessionMode);
    FocusSessionService.instance.stopPlannedSessionWatch();
    _announcer.disconnect();
    NotificationService.instance
      ..detach()
      ..stopMonitoring();
    MenuBarService.instance.detach();
    _mindfulness.stopMonitoring();
    _awareness.stopMonitoring();
    _tracker.stopTracking();
    BackgroundAppsService.instance.stop();
    _dailyReset
      ..beforeReset = null
      ..dispose();
    _healthMonitor.dispose();
    today.dispose();
    notices.dispose();
    sessionMode.dispose();
    super.dispose();
  }

  /// Where a click on a macOS notification lands.
  void _goByName(String place) =>
      go(AppPlace.values.asNameMap()[place] ?? AppPlace.day);

  Future<void> _startServices() async {
    // One failing service must not keep the others from starting; recording
    // matters most.
    Future<void> attempt(String name, Future<void> Function() start) async {
      try {
        await start();
      } catch (e) {
        debugPrint('Starting $name failed: $e');
      }
    }

    await attempt('daily reset', _dailyReset.checkAndResetIfNeeded);
    if (!mounted) return;

    _healthMonitor.onUIRefreshNeeded = () {
      today.refresh();
      _healthMonitor.notifyUIRefreshed();
    };
    _healthMonitor.onAggressiveRefreshNeeded = () {
      // Draws the window again without rebuilding what is in it.
      WidgetsBinding.instance.scheduleForcedFrame();
      _healthMonitor.notifyUIRefreshed();
    };
    _healthMonitor.startMonitoring();

    await attempt('tracker', _tracker.startTracking);
    if (!mounted) return;
    // Not awaited: its channel answers only on a real macOS build, and
    // nothing else may wait on that.
    unawaited(attempt('background apps', BackgroundAppsService.instance.start));
    today.start();
    await attempt('reminders', _mindfulness.startMonitoring);
    if (!mounted) return;
    await attempt('awareness', _awareness.startMonitoring);
    if (!mounted) return;
    await attempt(
      'planned sessions',
      () async => FocusSessionService.instance.startPlannedSessionWatch(),
    );
    if (!mounted) return;
    await attempt(
      'notifications',
      NotificationService.instance.startMonitoring,
    );
  }

  @override
  void go(AppPlace place) {
    if (place == AppPlace.day) {
      today
        ..show(null)
        ..refreshSoon();
    }
    setState(() {
      _place = place;
      _visited.add(place);
    });
    _syncSessionMode();
  }

  @override
  void openDay(DateTime day) {
    go(AppPlace.day);
    today.show(day);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // On the desktop, resumed means the window is visible and focused.
    _windowInFront = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed) today.refreshSoon();
  }

  @override
  void onWindowFocus() {
    _windowInFront = true;
    today.refreshSoon();
  }

  @override
  void onWindowBlur() => _windowInFront = false;

  @override
  void onWindowMinimize() => _windowInFront = false;

  @override
  void onWindowRestore() => _windowInFront = true;

  @override
  void onWindowEnterFullScreen() => setState(() => _isFullScreen = true);

  @override
  void onWindowLeaveFullScreen() => setState(() => _isFullScreen = false);

  @override
  Widget build(BuildContext context) => _ShellScope(
    shell: this,
    child: PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !kIsWeb) TrayService.instance.hideToBackground();
      },
      // The old screens show their messages through this Scaffold.
      child: Scaffold(
        body: Column(
          children: [
            ValueListenableBuilder(
              valueListenable: sessionMode,
              builder: (context, isDark, _) => ShellHeader(
                place: _place,
                onGo: go,
                isDark: isDark,
                isFullScreen: _isFullScreen,
              ),
            ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  IndexedStack(
                    index: _place.index,
                    sizing: StackFit.expand,
                    children: [
                      for (final place in AppPlace.values)
                        if (place == _place ||
                            place.staysAlive && _visited.contains(place))
                          Builder(key: ValueKey(place), builder: place.build)
                        else
                          SizedBox.shrink(key: ValueKey(place)),
                    ],
                  ),
                  Positioned(
                    top: 12,
                    right: 16,
                    child: NoticeHost(controller: notices),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
