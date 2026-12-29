import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cuddly_waffle/i18n/language.dart';
import 'package:cuddly_waffle/models/app_limit.dart';
import 'package:cuddly_waffle/models/focus_streak.dart';
import 'package:cuddly_waffle/models/mindful_prompt.dart';
import 'package:cuddly_waffle/models/mindful_rule.dart';
import 'package:cuddly_waffle/services/app_clock.dart';
import 'package:cuddly_waffle/services/awareness_service.dart';
import 'package:cuddly_waffle/services/background_apps_service.dart';
import 'package:cuddly_waffle/services/focus_session_service.dart';
import 'package:cuddly_waffle/services/macos_app_tracker.dart';
import 'package:cuddly_waffle/services/mindfulness_service.dart';
import 'package:cuddly_waffle/services/notification_service.dart';
import 'package:cuddly_waffle/services/old_version_data.dart';
import 'package:cuddly_waffle/services/storage_service.dart';
import 'package:cuddly_waffle/services/volume_service.dart';
import 'package:cuddly_waffle/ui/announcer.dart';
import 'package:cuddly_waffle/ui/background_view.dart';
import 'package:cuddly_waffle/ui/temperature_strip.dart';
import 'package:cuddly_waffle/ui/day_controller.dart';
import 'package:cuddly_waffle/ui/day_model.dart';
import 'package:cuddly_waffle/ui/day_view.dart';
import 'package:cuddly_waffle/ui/docker_model.dart';
import 'package:cuddly_waffle/ui/focus_controller.dart';
import 'package:cuddly_waffle/ui/focus_plan_dialog.dart';
import 'package:cuddly_waffle/ui/focus_strings.dart';
import 'package:cuddly_waffle/ui/focus_view.dart';
import 'package:cuddly_waffle/ui/history_model.dart';
import 'package:cuddly_waffle/ui/menu_bar_strings.dart';
import 'package:cuddly_waffle/ui/month_view.dart';
import 'package:cuddly_waffle/ui/notices.dart';
import 'package:cuddly_waffle/ui/places.dart';
import 'package:cuddly_waffle/ui/rules_controller.dart';
import 'package:cuddly_waffle/ui/rules_view.dart';
import 'package:cuddly_waffle/ui/ui_strings.dart';
import 'package:cuddly_waffle/ui/volume_dialog.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';
import 'package:cuddly_waffle/ui/volume_view.dart';
import 'package:cuddly_waffle/ui/week_view.dart';

import '../../support/fake_notifications.dart';
import '../../support/storage.dart';
import '../background_view_golden_test.dart'
    show sampleData, sampleHotNight, sampleTemperature;
import '../day_view_golden_test.dart' show at, clickAt, dayData, stripPoint;
import '../rules_view_golden_test.dart' show weekRecords;
import '../volume_view_golden_test.dart'
    show
        fakeApp,
        sampleDocker,
        sampleClosedProject,
        sampleFolders,
        sampleFoldersBytes,
        sampleMeasurement,
        sampleProjects,
        sampleSearchFolders,
        storedService,
        withProjects;
import 'harness.dart';
import 'sample_days.dart';
import 'sample_history.dart';

/// Every place, dialog, menu, notice and state of the interface, one after
/// the other. A test opens a stop in Vietnamese and then changes the
/// language, with everything open that is open.
typedef TourStop = Future<void> Function(WidgetTester tester, Size size);

/// Runs [visit] at every stop, each in a test of its own that begins in
/// Vietnamese on a Vietnamese Mac.
void tour(
  String what, {
  required Size size,
  required Future<void> Function(WidgetTester tester, String stop) visit,
}) {
  group('$what at ${size.width.round()}x${size.height.round()}:', () {
    for (final stop in tourStops.keys) {
      testWidgets(stop, (tester) => _visit(tester, stop, size, visit));
    }
  });
}

/// One stop, for an image of it.
void visitStop(
  String description,
  String stop, {
  required Size size,
  required Future<void> Function(WidgetTester tester) visit,
}) => goldenTest(
  description,
  (tester) => _visit(tester, stop, size, (tester, _) => visit(tester)),
);

Future<void> _visit(
  WidgetTester tester,
  String stop,
  Size size,
  Future<void> Function(WidgetTester tester, String stop) visit,
) async {
  await _prepare();
  try {
    await tourStops[stop]!(tester, size);
    await visit(tester, stop);
  } finally {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
    _tidy();
  }
}

/// Changes the language as a click in "App và quy tắc" does.
Future<void> switchTo(WidgetTester tester, UiLanguage language) async {
  await Language.instance.choose(language);
  Language.languagesOfMacForTesting = [language.name];
  await Language.instance.askMac();
  await settle(tester);
}

/// Unlike pumpAndSettle, not kept up by something that turns for ever.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

final DateTime _now = DateTime(2026, 12, 23, 15, 20);
final StorageService _storage = StorageService.instance;
late FocusSessionService _focusService;
late FocusUiController _focus;
late DateTime _clock;
String? _front;

Future<void> _prepare() async {
  SharedPreferences.setMockInitialValues({});
  await clearStorage();
  Language.languagesOfMacForTesting = ['vi'];
  Language.instance.reset();
  AppClock.use(() => _now);
  NotificationService.useForTesting(
    NotificationService.forTesting(system: FakeSystem()),
  );
  BackgroundTabs.current = BackgroundTab.running;
  _clock = DateTime(2026, 12, 23, 15);
  _front = 'Orca';
  _focusService = FocusSessionService.forTesting(
    now: () => _clock,
    currentApp: () => _front,
    awareness: AwarenessService.forTesting(
      now: () => _clock,
      currentApp: () => null,
    ),
  );
  _focus = FocusUiController.forTesting(
    service: _focusService,
    now: () => _clock,
    frontAppOf: () => _front,
  );
}

void _tidy() {
  _focusService.discardAll();
  AppClock.use(null);
  NotificationService.useForTesting(null);
  VolumeService.useForTesting(null);
  OldVersionData.home = null;
  BackgroundAppsService.useForTesting(null);
  BackgroundTabs.current = BackgroundTab.running;
  Language.languagesOfMacForTesting = ['vi'];
  Language.instance.reset();
}

/// The session timer, ten seconds at a time.
Future<void> _ticks(String? app, int count) async {
  for (var i = 0; i < count; i++) {
    _front = app;
    _clock = _clock.add(const Duration(milliseconds: 10137));
    await _focusService.runMetricsTick();
  }
  _focus.clock.value = _clock;
}

final Map<String, TourStop> tourStops = {
  ..._dayStops,
  ..._historyStops,
  ..._rulesStops,
  ..._focusStops,
  ..._backgroundStops,
  ..._volumeStops,
  ..._clearDialogStops,
  ..._noticeStops,
};

// --- Day -------------------------------------------------------------------

StripSession _session(int from, int to, FocusType type, {int? score}) =>
    StripSession(at(from, 5), at(to, 0), type: type, score: score);

FocusSession _plan(FocusType type, DateTime start, {int minutes = 45}) =>
    FocusSession(
      id: 'plan ${type.name}',
      type: type,
      state: FocusSessionState.planned,
      startTime: start,
      targetDuration: Duration(minutes: minutes),
    );

final PlannedSessions _planned = PlannedSessions([
  _plan(FocusType.creative, at(16, 0), minutes: 60),
  _plan(FocusType.study, DateTime(2026, 12, 24, 9, 30)),
]);

DayData _usualDay({bool withInput = true}) {
  final data = dayData(
    normalDay(),
    now: _now,
    sessions: [
      _session(8, 9, FocusType.pomodoro, score: 100),
      _session(13, 15, FocusType.deepWork, score: 95),
    ],
    score: 78,
  );
  return DayData(
    summary: data.summary,
    focusSessions: data.focusSessions,
    healthScore: data.healthScore,
    planned: _planned,
    input: withInput ? data.input : null,
  );
}

Future<void> _pumpDay(
  WidgetTester tester,
  Size size,
  DayData data, {
  bool withSteps = false,
}) => pumpInWindow(
  tester,
  DayView(
    data: data,
    clock: ValueNotifier(_now),
    onChangeGroup: (_, _) {},
    onSetLimit: () {},
    steps: withSteps
        ? DaySteps(onPrevious: () {}, onNext: () {}, onToday: () {})
        : null,
  ),
  size: size,
);

Future<void> _hover(WidgetTester tester, Offset position) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  await mouse.moveTo(position);
  await tester.pump(const Duration(seconds: 1));
  await settle(tester);
}

/// Apps in the background, for the line under the apps of the day.
Future<void> _runInBackground() async {
  final service = BackgroundAppsService.forTesting(
    sampler: () async => [
      fakeApp('OrbStack', pid: 860, memory: 6500000000),
      fakeApp('Telegram', pid: 421, memory: 659000000),
    ],
    now: () => _now,
  );
  BackgroundAppsService.useForTesting(service);
  await service.sampleNow();
}

final Map<String, TourStop> _dayStops = {
  'day': (tester, size) async {
    await _runInBackground();
    await _pumpDay(tester, size, _usualDay());
  },
  'day, all apps': (tester, size) async {
    await _pumpDay(tester, size, _usualDay());
    await tester.ensureVisible(find.textContaining('Xem thêm'));
    await tester.tap(find.textContaining('Xem thêm'));
    await settle(tester);
  },
  'day, an opened app': (tester, size) async {
    await _pumpDay(tester, size, _usualDay());
    await tester.tap(find.text('Orca'));
    await settle(tester);
  },
  'day, an opened app without input figures': (tester, size) async {
    await _pumpDay(tester, size, _usualDay(withInput: false));
    await tester.tap(find.text('Orca'));
    await settle(tester);
  },
  'day, a chosen block': (tester, size) async {
    final data = _usualDay();
    await _pumpDay(tester, size, data);
    await clickAt(tester, at(13, 40), data.summary.hours);
  },
  'day, a chosen block without input figures': (tester, size) async {
    final data = _usualDay(withInput: false);
    await _pumpDay(tester, size, data);
    await clickAt(tester, at(13, 40), data.summary.hours);
  },
  'day, the menu of the groups': (tester, size) async {
    final data = _usualDay();
    await _pumpDay(tester, size, data);
    await clickAt(tester, at(13, 40), data.summary.hours);
    await tester.tap(find.text('Đổi nhóm').first);
    await settle(tester);
  },
  'day, the tooltip of a block': (tester, size) async {
    final data = _usualDay();
    await _pumpDay(tester, size, data);
    await _hover(tester, stripPoint(tester, at(13, 40), data.summary.hours));
  },
  'day, the tooltip of a session': (tester, size) async {
    final data = _usualDay();
    await _pumpDay(tester, size, data);
    await _hover(
      tester,
      stripPoint(tester, at(13, 40), data.summary.hours) + const Offset(0, -65),
    );
  },
  'day, the tooltip of a plan': (tester, size) async {
    final data = _usualDay();
    await _pumpDay(tester, size, data);
    await _hover(tester, stripPoint(tester, at(16, 30), data.summary.hours));
  },
  'day, the tooltip of an app': (tester, size) async {
    await _pumpDay(tester, size, _usualDay());
    await _hover(tester, tester.getCenter(find.text('Orca')));
  },
  'day, busy': (tester, size) => _pumpDay(
    tester,
    size,
    dayData(
      busyDay(),
      now: at(18, 54),
      sessions: [
        for (final (index, type) in FocusType.values.indexed)
          StripSession(at(8 + index, 10), at(8 + index, 35), type: type),
      ],
      score: 41,
    ),
  ),
  'day, before anything was recorded': (tester, size) =>
      _pumpDay(tester, size, dayData(const [], now: at(8, 5))),
  'day, no work yet': (tester, size) => _pumpDay(
    tester,
    size,
    dayData([usage('Google Chrome', at(8, 0), at(8, 42))], now: at(8, 45)),
  ),
  'day, without permission': (tester, size) => _pumpDay(
    tester,
    size,
    dayData(const [], now: at(9, 12), permissionMissing: true),
  ),
  'day, permission lost': (tester, size) => _pumpDay(
    tester,
    size,
    dayData(normalDay(), now: _now, score: 78, permissionMissing: true),
  ),
};

// --- Week, Month, past days --------------------------------------------------

DayData _pastDay(DateTime day, {StoredDay? stored, bool withRecords = false}) =>
    DayData(
      summary: DaySummary.of(
        day: day,
        records: withRecords ? sampleDay(day, seed: 5, count: 200) : const [],
        groupOf: defaultGroup,
      ),
      healthScore: 71,
      stored: stored,
    );

StoredDay _stored({Duration? work, Duration? total}) => StoredDay(
  score: 71,
  work: work,
  total: total,
  distracting: const Duration(hours: 1, minutes: 12),
);

final DateTime _yesterday = DateTime(2026, 12, 22);
final DateTime _longAgo = DateTime(2025, 11, 4);
const Duration _someWork = Duration(hours: 4, minutes: 35);
const Duration _someTotal = Duration(hours: 6, minutes: 12);

Future<void> _pumpWeek(WidgetTester tester, Size size, History history) =>
    pumpInWindow(
      tester,
      WeekView(history: history, onOpenDay: (_) {}),
      size: size,
      place: AppPlace.week,
    );

Future<void> _pumpMonth(
  WidgetTester tester,
  Size size,
  History history, {
  int back = 0,
}) async {
  await pumpInWindow(
    tester,
    MonthView(history: history, onOpenDay: (_) {}),
    size: size,
    place: AppPlace.month,
  );
  for (var i = 0; i < back; i++) {
    await tester.tap(find.byIcon(Icons.chevron_left));
    await settle(tester);
  }
}

final Map<String, TourStop> _historyStops = {
  'week': (tester, size) => _pumpWeek(tester, size, sampleHistory()),
  'week, days without records': (tester, size) => _pumpWeek(
    tester,
    size,
    history(
      records: normalDay(),
      scores: [
        storedScore(
          DateTime(2026, 12, 18, 20),
          score: 100,
          work: const Duration(hours: 12, minutes: 44),
          total: const Duration(hours: 14, minutes: 2),
        ),
        storedScore(DateTime(2026, 12, 19, 20), score: 9),
      ],
    ),
  ),
  'week, a little work': (tester, size) => _pumpWeek(
    tester,
    size,
    history(records: [usage('Code', at(8, 0), at(8, 5))]),
  ),
  'week, no work': (tester, size) => _pumpWeek(
    tester,
    size,
    history(records: [usage('Google Chrome', at(8, 0), at(8, 42))]),
  ),
  'week, empty': (tester, size) => _pumpWeek(tester, size, history()),
  'month': (tester, size) => _pumpMonth(tester, size, sampleHistory()),
  'month, a tooltip': (tester, size) async {
    await _pumpMonth(tester, size, sampleHistory());
    await _hover(tester, tester.getCenter(find.text('16')));
  },
  'month, older days': (tester, size) =>
      _pumpMonth(tester, size, sampleHistory(), back: 1),
  'month, only stored days': (tester, size) =>
      _pumpMonth(tester, size, sampleHistory(), back: 4),
  'month, only scores': (tester, size) => _pumpMonth(
    tester,
    size,
    history(scores: [storedScore(DateTime(2026, 11, 3, 20), score: 47)]),
    back: 1,
  ),
  'month, empty': (tester, size) => _pumpMonth(tester, size, history()),
  'month, an empty one between others': (tester, size) => _pumpMonth(
    tester,
    size,
    history(scores: [storedScore(DateTime(2026, 9, 3, 20), score: 47)]),
    back: 1,
  ),
  for (final (name, day) in [
    ('yesterday', _yesterday),
    ('a day long ago', _longAgo),
  ]) ...{
    name: (tester, size) => _pumpDay(
      tester,
      size,
      _pastDay(day, withRecords: true),
      withSteps: true,
    ),
    for (final (known, work, total) in <(String, Duration?, Duration?)>[
      ('work and total', _someWork, _someTotal),
      ('no work, total', Duration.zero, _someTotal),
      ('work only', _someWork, null),
      ('no work only', Duration.zero, null),
      ('total only', null, _someTotal),
      ('nothing but the score', null, null),
    ])
      '$name, $known': (tester, size) => _pumpDay(
        tester,
        size,
        _pastDay(
          day,
          stored: _stored(work: work, total: total),
        ),
        withSteps: true,
      ),
    '$name, unknown': (tester, size) =>
        _pumpDay(tester, size, _pastDay(day), withSteps: true),
  },
};

// --- Apps and rules ----------------------------------------------------------

Future<void> _pumpRules(
  WidgetTester tester,
  Size size, {
  bool tracking = true,
}) async {
  final controller = RulesController(
    now: () => _now,
    tracker: MacOSAppTracker.forTesting(
      runProcess: (_, _) async => ProcessResult(0, 1, '', 'busy'),
      now: () => _now,
    ),
  );
  controller.tracker.trackingActive.value = tracking;
  await controller.load();
  await pumpInWindow(
    tester,
    RulesView(controller: controller),
    size: size,
    place: AppPlace.rules,
  );
}

Future<void> _fillRules() async {
  await _storage.saveAppUsage(weekRecords());
  await _storage.saveAppLimits([
    for (final (app, minutes) in [
      ('Google Chrome', 60),
      ('Safari', 30),
      ('Telegram', 90),
    ])
      AppLimit(
        appName: app,
        dailyLimit: Duration(minutes: minutes),
        isEnabled: true,
        createdAt: DateTime(2026, 11, 2, 19, 4),
      ),
  ]);
  // The widest cell of the column, and the first rows of the table.
  for (final app in ['Zalo', 'Orca']) {
    await MindfulnessService.instance.setReminderOverride(
      app,
      const ReminderOverride(after: Duration(minutes: 15), workHoursOnly: true),
    );
  }
}

TourStop _rulesMenu(String label) => (tester, size) async {
  await _fillRules();
  await _pumpRules(tester, size);
  final cell = find.bySemanticsLabel(RegExp('^$label Orca'));
  await tester.ensureVisible(cell);
  await tester.tap(cell);
  await settle(tester);
};

final Map<String, TourStop> _rulesStops = {
  'rules': (tester, size) async {
    await _fillRules();
    await _pumpRules(tester, size);
  },
  'rules, all apps': (tester, size) async {
    await _fillRules();
    await _pumpRules(tester, size);
    await tester.ensureVisible(find.textContaining('Xem thêm'));
    await tester.tap(find.textContaining('Xem thêm'));
    await settle(tester);
  },
  'rules, empty': (tester, size) => _pumpRules(tester, size),
  'rules, tracking paused': (tester, size) =>
      _pumpRules(tester, size, tracking: false),
  'rules, no match': (tester, size) async {
    await _fillRules();
    await _pumpRules(tester, size);
    await tester.enterText(find.byType(TextField), 'xyz');
    await settle(tester);
  },
  'rules, the menu of the groups': _rulesMenu('Nhóm của'),
  'rules, the menu of the limits': _rulesMenu('Giới hạn mỗi ngày của'),
  'rules, the menu of the reminders': _rulesMenu('Nhắc nhở cho'),
  'rules, notifications off': (tester, size) async {
    await NotificationService.instance.askPermission();
    await _pumpRules(tester, size);
  },
  'rules, notifications on': (tester, size) async {
    NotificationService.useForTesting(
      NotificationService.forTesting(system: FakeSystem()..enabled = true),
    );
    await _pumpRules(tester, size);
  },
  'rules, before deleting everything': _askToDelete,
  'rules, before deleting everything, with an old version':
      (tester, size) async {
        final home = Directory.systemTemp.createTempSync('old_version');
        addTearDown(() => home.deleteSync(recursive: true));
        const id = OldVersionData.bundleId;
        for (final place in [
          'Application Support/$id',
          'Preferences/$id.plist',
        ]) {
          Directory('${home.path}/Library/$place').createSync(recursive: true);
        }
        OldVersionData.home = home.path;
        await _askToDelete(tester, size);
      },
};

Future<void> _askToDelete(WidgetTester tester, Size size) async {
  await _pumpRules(tester, size);
  await tester.ensureVisible(find.text('Xoá toàn bộ dữ liệu'));
  await tester.tap(find.text('Xoá toàn bộ dữ liệu'));
  await settle(tester);
}

// --- Focus -------------------------------------------------------------------

const FocusSetup _setup = FocusSetup(
  freeMinutes: 40,
  chosenApps: ['Google Chrome', 'Safari'],
  appOptions: ['Orca', 'Google Chrome', 'Claude', 'Code', 'Safari', 'Slack'],
);

Future<void> _pumpFocus(
  WidgetTester tester,
  Size size, {
  FocusSetup setup = _setup,
}) => pumpInWindow(
  tester,
  FocusView(
    controller: _focus,
    onBackToDay: () {},
    loadSetup: () async => setup,
  ),
  size: size,
  place: AppPlace.focus,
  isDark: _focus.isInSession,
);

Future<void> _startSession({
  List<String> blocked = const ['Google Chrome', 'Safari'],
  List<String> allowed = const [],
  Duration length = const Duration(minutes: 25),
}) async {
  await _focusService.startFocusSession(
    type: FocusType.pomodoro,
    targetDuration: length,
    blockedApps: blocked,
    allowedApps: allowed,
  );
  await _ticks('Orca', 31);
}

Future<void> _pumpPlanDialog(
  WidgetTester tester,
  Size size, {
  FocusSession? planned,
  FocusType type = FocusType.creative,
  String? typed,
}) async {
  await pumpInWindow(
    tester,
    Center(
      child: PlanSessionDialog(now: _now, initialType: type, planned: planned),
    ),
    size: size,
    place: AppPlace.focus,
  );
  if (typed == null) return;
  await tester.enterText(find.byType(TextField), typed);
  await settle(tester);
}

final Map<String, TourStop> _focusStops = {
  'focus': (tester, size) => _pumpFocus(tester, size),
  'focus, a free length': (tester, size) =>
      _pumpFocus(tester, size, setup: _setup.copyWith(type: FocusType.general)),
  'focus, all other apps': (tester, size) =>
      _pumpFocus(tester, size, setup: _setup.copyWith(allowMode: true)),
  'focus, no apps chosen': (tester, size) =>
      _pumpFocus(tester, size, setup: _setup.copyWith(chosenApps: const [])),
  'focus, no apps to offer': (tester, size) =>
      _pumpFocus(tester, size, setup: const FocusSetup()),
  'focus, a plan is due': (tester, size) => _pumpFocus(
    tester,
    size,
    setup: _setup.copyWith(duePlans: [_plan(FocusType.deepWork, at(15, 18))]),
  ),
  'session': (tester, size) async {
    await _startSession();
    await _pumpFocus(tester, size);
  },
  'session, distracted': (tester, size) async {
    await _startSession();
    await _ticks('Google Chrome', 5);
    await _ticks('Orca', 9);
    await _ticks('Safari', 3);
    await _ticks('Orca', 9);
    await _pumpFocus(tester, size);
  },
  'session, the app in front unknown': (tester, size) async {
    await _startSession();
    await _ticks(null, 2);
    await _pumpFocus(tester, size);
  },
  'session, paused': (tester, size) async {
    await _startSession();
    await _focusService.pauseCurrentSession();
    _clock = _clock.add(const Duration(minutes: 2, seconds: 13));
    _focus.clock.value = _clock;
    await _pumpFocus(tester, size);
  },
  'session, the Mac slept': (tester, size) async {
    await _startSession(length: const Duration(minutes: 45));
    _clock = _clock.add(const Duration(minutes: 18, seconds: 41));
    await _focusService.runMetricsTick();
    await _ticks('Orca', 3);
    await _pumpFocus(tester, size);
  },
  'session, not tracked': (tester, size) async {
    await _startSession(blocked: const []);
    await _pumpFocus(tester, size);
  },
  'session, all other apps': (tester, size) async {
    await _startSession(blocked: const [], allowed: ['Orca', 'Code']);
    await _pumpFocus(tester, size);
  },
  'result': (tester, size) async {
    await _startSession();
    await _ticks('Google Chrome', 6);
    while (_focusService.hasActiveSession) {
      await _ticks('Orca', 1);
    }
    await _pumpFocus(tester, size);
  },
  'result, ended early': (tester, size) async {
    await _startSession();
    await _focusService.endCurrentSession();
    await _pumpFocus(tester, size);
  },
  'result, no score': (tester, size) async {
    await _startSession(blocked: const []);
    await _focusService.endCurrentSession();
    await _pumpFocus(tester, size);
  },
  'result, the Mac slept': (tester, size) async {
    await _startSession();
    _clock = _clock.add(const Duration(hours: 8));
    await _focusService.runMetricsTick();
    await _pumpFocus(tester, size);
  },
  'plan': (tester, size) => _pumpPlanDialog(tester, size),
  'plan, a free length': (tester, size) =>
      _pumpPlanDialog(tester, size, type: FocusType.general),
  'plan, changed': (tester, size) =>
      _pumpPlanDialog(tester, size, planned: _planned.upcoming.last),
  'plan, no time of day': (tester, size) =>
      _pumpPlanDialog(tester, size, typed: 'x'),
  'plan, in the past': (tester, size) =>
      _pumpPlanDialog(tester, size, typed: '8:00'),
};

// --- Running in the background -------------------------------------------------

Future<void> _pumpBackground(WidgetTester tester, Size size) => pumpInWindow(
  tester,
  BackgroundView(data: sampleData()),
  size: size,
  place: AppPlace.background,
);

final Map<String, TourStop> _backgroundStops = {
  'background': _pumpBackground,
  'background, opened rows': (tester, size) async {
    await _pumpBackground(tester, size);
    await tester.tap(find.textContaining('Tailscale'));
    await settle(tester);
  },
  'background, opened tools': (tester, size) async {
    await _pumpBackground(tester, size);
    await tester.ensureVisible(find.textContaining('Công cụ'));
    await tester.tap(find.textContaining('Công cụ'));
    await settle(tester);
  },
  // How hot the Mac is: in words where no sensor is usable, a step of the
  // strip under the pointer, and a day that was measured from midnight on.
  'background, heat in words': (tester, size) => pumpInWindow(
    tester,
    BackgroundView(
      data: sampleData(temperature: sampleTemperature(inDegrees: false)),
    ),
    size: size,
    place: AppPlace.background,
  ),
  'background, a step of the heat strip': (tester, size) async {
    await _pumpBackground(tester, size);
    // 14:22 of the hours from 7 to 20.
    final strip = tester.getRect(find.byType(TemperatureStrip));
    await _hover(
      tester,
      Offset(strip.left + strip.width * 442 / 780, strip.center.dy),
    );
  },
  'background, a hot night': (tester, size) => pumpInWindow(
    tester,
    BackgroundView(data: sampleData(temperature: sampleHotNight())),
    size: size,
    place: AppPlace.background,
  ),
  'background, nothing there': (tester, size) => pumpInWindow(
    tester,
    const BackgroundView(
      data: BackgroundViewData(apps: [], tools: []),
    ),
    size: size,
  ),
  'background, reading': (tester, size) =>
      pumpInWindow(tester, const BackgroundView(data: null), size: size),
  'background, failed': (tester, size) => pumpInWindow(
    tester,
    const BackgroundView(data: null, failed: true),
    size: size,
  ),
};

// --- Storage -------------------------------------------------------------------

Future<void> _pumpVolume(
  WidgetTester tester,
  Size size, {
  DockerState? docker,
  int? macOS,
  void Function(VolumeMeasurement measurement)? change,
}) async {
  final measurement = sampleMeasurement();
  if (docker != null) measurement.docker = docker.usage;
  change?.call(measurement);
  VolumeService.useForTesting(
    storedService(measurement, docker: docker, macOS: macOS),
  );
  BackgroundTabs.current = BackgroundTab.volume;
  await pumpInWindow(
    tester,
    const BackgroundTabs(),
    size: size,
    place: AppPlace.background,
  );
}

Future<void> _openRow(WidgetTester tester, String name) async {
  // Pressed, such a line says something else.
  final more = find.textContaining(RegExp(r'Xem thêm \d+ mục'));
  while (more.evaluate().isNotEmpty) {
    await tester.ensureVisible(more.first);
    await tester.tap(more.first);
    await settle(tester);
  }
  await tester.ensureVisible(find.text(name));
  await tester.tap(find.text(name));
  await settle(tester);
}

DockerState _dockerWith({
  int unused = 0,
  int dangling = 0,
  int cache = 0,
  int volumes = 0,
}) => DockerState(
  usage: DockerUsage(
    unusedImages: unused,
    danglingImages: dangling,
    buildCache: cache,
    unusedVolumes: volumes * 700000000,
    volumeCount: volumes,
  ),
);

Future<void> _pumpVolumeView(
  WidgetTester tester,
  Size size,
  VolumeViewData data,
) => pumpInWindow(
  tester,
  // As in the app, where the folders for Unity projects can be chosen.
  VolumeView(data: data, onAddFolder: () {}, onRemoveFolder: (_) {}),
  size: size,
  place: AppPlace.background,
);

final Map<String, TourStop> _volumeStops = {
  'storage': (tester, size) => _pumpVolume(tester, size),
  for (final entry in volumeCatalog)
    if (sampleMeasurement().shown(entry.group).contains(entry))
      'storage, ${entry.id}': (tester, size) async {
        await _pumpVolume(tester, size);
        await _openRow(tester, _vietnameseNames[entry.id]!);
      },
  'storage, all Docker images': (tester, size) async {
    await _pumpVolume(tester, size);
    await _openRow(tester, 'Docker');
    final more = find.textContaining('Xem thêm 3 image');
    await tester.ensureVisible(more);
    await tester.tap(more);
    await settle(tester);
  },
  for (final (name, docker) in [
    ('images only', _dockerWith(unused: 2000000000, dangling: 1300000000)),
    ('cache only', _dockerWith(cache: 400000000)),
    ('volumes only', _dockerWith(volumes: 1)),
  ])
    'storage, Docker with $name': (tester, size) async {
      await _pumpVolume(tester, size, docker: docker);
      await _openRow(tester, 'Docker');
    },
  // The copies of photo analysis are not in the sample: on most Macs there
  // are none worth a row.
  'storage, photo analysis': (tester, size) async {
    await _pumpVolume(
      tester,
      size,
      change: (measurement) => measurement.bytes[_photoAnalysis] = 48000000000,
    );
    await _openRow(tester, _vietnameseNames[_photoAnalysis]!);
  },
  'storage, photo analysis not readable': (tester, size) async {
    await _pumpVolume(
      tester,
      size,
      change: (measurement) => measurement.unreadable.add(_photoAnalysis),
    );
    await _openRow(tester, _vietnameseNames[_photoAnalysis]!);
  },
  // While macOS waits for its owner to say whether the app may look there.
  'storage, photo analysis while macOS asks': (tester, size) async {
    await _pumpVolumeView(
      tester,
      size,
      VolumeViewData(
        measurement: sampleMeasurement(),
        asking: const {_photoAnalysis},
      ),
    );
    await _openRow(tester, _vietnameseNames[_photoAnalysis]!);
  },
  'storage, Unity folder while macOS asks': (tester, size) async {
    await _pumpVolumeView(
      tester,
      size,
      VolumeViewData(
        measurement: sampleMeasurement(),
        searchFolders: sampleSearchFolders,
        askingFolders: {sampleSearchFolders.first},
        unityProjects: const [],
      ),
    );
    await _scrollToEnd(tester);
  },
  // Neither are the places that only some Macs have: the cache of Chrome,
  // the browsers of two more tools, one of them under its old and its new
  // name, and the old versions of Claude Code.
  for (final id in _moreCaches)
    'storage, $id': (tester, size) async {
      await _pumpVolume(
        tester,
        size,
        change: (measurement) => measurement.bytes[id] = 970000000,
      );
      await _openRow(tester, _vietnameseNames[id]!);
    },
  // The folders of /private/tmp are only known by name while the tab is
  // open, so the stored measurement shows the row without them.
  'storage, tmp without its folders': (tester, size) async {
    await _pumpVolume(
      tester,
      size,
      change: (measurement) => measurement.bytes[_tmp] = sampleFoldersBytes,
    );
    await _openRow(tester, _vietnameseNames[_tmp]!);
  },
  'storage, tmp': (tester, size) async {
    await _pumpVolumeView(tester, size, _withFolders());
    await _openRow(tester, _vietnameseNames[_tmp]!);
  },
  'storage, every folder in tmp': (tester, size) async {
    await _pumpVolumeView(tester, size, _withFolders());
    await _openRow(tester, _vietnameseNames[_tmp]!);
    final more = find.textContaining('Xem thêm 2 thư mục');
    await tester.ensureVisible(more);
    await tester.tap(more);
    await settle(tester);
  },
  'storage, one more folder in tmp': (tester, size) async {
    await _pumpVolumeView(
      tester,
      size,
      _withFolders(sampleFolders.take(6).toList()),
    );
    await _openRow(tester, _vietnameseNames[_tmp]!);
  },
  // What only macOS can remove stands below both groups.
  'storage, Apple Intelligence': (tester, size) async {
    await _pumpVolume(
      tester,
      size,
      macOS: 15,
      change: (measurement) =>
          measurement.bytes[VolumeEntry.appleIntelligenceId] = 9700000000,
    );
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -2000),
    );
    await settle(tester);
  },
  // Without Full Disk Access macOS does not let the app look into the
  // folders of the models, so that is how most Macs show the advice.
  'storage, Apple Intelligence not measured': (tester, size) async {
    await _pumpVolume(
      tester,
      size,
      macOS: 15,
      change: (measurement) =>
          measurement.unreadable.add(VolumeEntry.appleIntelligenceId),
    );
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -2000),
    );
    await settle(tester);
  },
  // Its owner hid the advice: one line offers to bring it back.
  'storage, Apple Intelligence hidden': (tester, size) async {
    await _pumpVolume(
      tester,
      size,
      macOS: 15,
      change: (measurement) => measurement
        ..unreadable.add(VolumeEntry.appleIntelligenceId)
        ..hidden.add(VolumeEntry.appleIntelligenceId),
    );
    await _scrollToEnd(tester);
  },
  // A cache that could not be read is no container of another program, and
  // its row says less.
  'storage, a cache that could not be read': (tester, size) async {
    await _pumpVolume(
      tester,
      size,
      change: (measurement) => measurement.unreadable.add('puppeteer'),
    );
    await _openRow(tester, _vietnameseNames['puppeteer']!);
  },
  // The Library folders of Unity projects: the one line that offers to
  // choose folders stands below both groups in every stop above.
  'storage, Unity offer': (tester, size) async {
    await _pumpVolume(tester, size);
    await _scrollToEnd(tester);
  },
  'storage, Unity project': (tester, size) async {
    await _pumpVolumeView(tester, size, withProjects());
    await _openRow(tester, _spaceGame);
  },
  'storage, Unity worktree': (tester, size) async {
    await _pumpVolumeView(tester, size, withProjects());
    await _openRow(tester, 'Library của dự án Unity main/unity');
  },
  // A Library that could not be read has a row that says so, and no button.
  'storage, Unity project not readable': (tester, size) async {
    await _pumpVolumeView(
      tester,
      size,
      VolumeViewData(
        measurement: sampleMeasurement(),
        searchFolders: sampleSearchFolders,
        unityProjects: const [...sampleProjects, sampleClosedProject],
      ),
    );
    await _openRow(tester, 'Library của dự án Unity closed-game');
  },
  'storage, Unity folders': (tester, size) async {
    await _pumpVolumeView(
      tester,
      size,
      withProjects(
        troubles: const {
          'Projects/games': FolderTrouble.missing,
          'Work': FolderTrouble.unsafe,
          'Documents/Unity': FolderTrouble.unreadable,
        },
      ),
    );
    await _scrollToEnd(tester);
  },
  for (final refusal in FolderRefusal.values)
    'storage, Unity folder not taken, ${refusal.name}': (tester, size) async {
      await _pumpVolumeView(tester, size, withProjects(refusal: refusal));
      await _scrollToEnd(tester);
    },
  'storage, Unity nothing found': (tester, size) async {
    await _pumpVolumeView(
      tester,
      size,
      VolumeViewData(
        measurement: sampleMeasurement(),
        searchFolders: sampleSearchFolders,
        unityProjects: const [],
      ),
    );
    await _scrollToEnd(tester);
  },
  'storage, Unity still looking': (tester, size) async {
    await _pumpVolumeView(
      tester,
      size,
      VolumeViewData(
        measurement: sampleMeasurement(),
        measuring: const {VolumeEntry.unityId},
        searchFolders: sampleSearchFolders.take(1).toList(),
      ),
    );
    await _scrollToEnd(tester);
  },
  'storage, first measuring': (tester, size) => _pumpVolumeView(
    tester,
    size,
    const VolumeViewData(measurement: null, measuring: {'go-build'}),
  ),
  'storage, measuring again': (tester, size) => _pumpVolumeView(
    tester,
    size,
    VolumeViewData(
      measurement: VolumeMeasurement(at: _now, bytes: {'uv': 2500000000}),
      measuring: const {'android-avd'},
    ),
  ),
  'storage, nothing there': (tester, size) => _pumpVolumeView(
    tester,
    size,
    VolumeViewData(
      measurement: VolumeMeasurement(at: _now, bytes: {}),
    ),
  ),
  'storage, not measurable': (tester, size) => _pumpVolumeView(
    tester,
    size,
    const VolumeViewData(measurement: null, available: false),
  ),
};

/// What the rows are called before the language changes.
const Map<String, String> _vietnameseNames = {
  'go-build': 'Bộ nhớ đệm build của Go',
  'go-mod': 'Kho module Go đã tải',
  'gradle': 'Bộ nhớ đệm Gradle',
  'npm-cache': 'Bộ nhớ đệm npm',
  'npx': 'Gói npx đã chạy',
  'uv': 'Bộ nhớ đệm uv',
  'bun': 'Bộ nhớ đệm Bun',
  'updaters': 'Bản cập nhật còn sót lại',
  'homebrew': 'Bộ nhớ đệm Homebrew',
  'pip': 'Bộ nhớ đệm pip',
  'claude-vm': 'Máy ảo của app Claude',
  'android-avd': 'Máy ảo Android',
  'codex-runtimes': 'Runtime của Codex',
  'playwright': 'Trình duyệt của Playwright',
  'simulators': 'Máy ảo iOS của Xcode',
  'codebase-memory': 'Chỉ mục của codebase-memory',
  _photoAnalysis: 'Bản sao dở dang của phân tích ảnh macOS',
  VolumeEntry.dockerId: 'Docker',
  'chrome': 'Bộ nhớ đệm Chrome',
  'puppeteer': 'Trình duyệt của Puppeteer',
  'camoufox': 'Trình duyệt của Camoufox',
  'camoucat': 'Trình duyệt của Camoucat',
  _claudeCode: 'Bản cũ của Claude Code',
  _tmp: 'Thư mục lớn trong /private/tmp',
};

const String _spaceGame = 'Library của dự án Unity space-game';

Future<void> _scrollToEnd(WidgetTester tester) async {
  await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -3000));
  await settle(tester);
}

const String _photoAnalysis = 'photo-analysis';
const String _claudeCode = 'claude-code';
const String _tmp = 'tmp';
const List<String> _moreCaches = [
  'chrome',
  'puppeteer',
  'camoufox',
  'camoucat',
  _claudeCode,
];

/// The sample with the row of /private/tmp and [folders] under it, as the
/// tab has them once it looked.
VolumeViewData _withFolders([List<LargeFolder> folders = sampleFolders]) =>
    VolumeViewData(
      measurement: sampleMeasurement()
        ..bytes[_tmp] = folders.fold(0, (sum, folder) => sum + folder.bytes),
      largeFolders: {_tmp: folders},
    );

// --- The dialog that clears -------------------------------------------------------

TourStop _clearDialog(ClearSubject subject, [ClearRun? run]) =>
    (tester, size) => pumpInWindow(
      tester,
      Center(
        child: ClearDialogContent(
          subject: subject,
          run: run,
          onCancel: () {},
          onConfirm: () {},
          onClose: () {},
          onStopGradle: () {},
        ),
      ),
      size: size,
      // Its circle turns for ever.
      settles: false,
      place: AppPlace.background,
    );

ClearRun _run(
  ClearPhase phase, {
  ClearTrouble? trouble,
  List<String> usedBy = const [],
  int files = 0,
  int? freed,
  int leftBehind = 0,
  Set<String> reasons = const {},
  int skipped = 0,
  List<String> removedNames = const [],
  bool canStopGradle = false,
}) => ClearRun.forTesting(
  entryId: 'go-build',
  phase: phase,
  trouble: trouble,
  usedBy: usedBy,
  expectedBytes: 21400000000,
  deletedFiles: files,
  deletedBytes: files * 170000,
  freedBytes: freed,
  leftBehind: leftBehind,
  leftReasons: reasons,
  skippedInUse: skipped,
  removedNames: removedNames,
  canStopGradle: canStopGradle,
);

final Map<String, TourStop> _clearDialogStops = () {
  final folder = FolderSubject(entryOf('go-build')!, 21400000000);
  final npx = FolderSubject(entryOf('npx')!, 4100000000);
  final gradle = FolderSubject(entryOf('gradle')!, 9800000000);
  final copies = FolderSubject(entryOf(_photoAnalysis)!, 48000000000);
  final versions = FolderSubject(entryOf(_claudeCode)!, 680000000);
  final chrome = FolderSubject(entryOf('chrome')!, 970000000);
  final project = UnitySubject(sampleProjects.first, 'space-game');
  final worktree = UnitySubject(sampleProjects[2], 'main/unity');
  final image = ImageSubject(sampleDocker.images[1]);
  final single = ImageSubject(sampleDocker.images.first);
  final docker = DockerPruneSubject(sampleDocker.usage);
  ClearRun refused(
    ClearTrouble trouble, {
    List<String> usedBy = const [],
    List<String> removedNames = const [],
  }) => _run(
    ClearPhase.refused,
    trouble: trouble,
    usedBy: usedBy,
    removedNames: removedNames,
  );
  return <String, TourStop>{
    for (final entry in volumeCatalog)
      // A project of Unity has a question of its own, see below.
      if (!entry.isDocker &&
          entry.group == VolumeGroup.clearNow &&
          entry.projects == null)
        'clear ${entry.id}?': _clearDialog(FolderSubject(entry, 2500000000)),
    'clear a Unity project?': _clearDialog(project),
    'clear a worktree of a Unity project?': _clearDialog(worktree),
    'Unity project, looking': _clearDialog(project, _run(ClearPhase.checking)),
    'Unity project, clearing': _clearDialog(
      project,
      _run(ClearPhase.running, files: 12840),
    ),
    'Unity project, open in Unity': _clearDialog(
      project,
      _run(ClearPhase.inUse, usedBy: ['Unity']),
    ),
    'Unity project, programs in the way': _clearDialog(
      worktree,
      _run(ClearPhase.inUse, usedBy: ['Unity', 'Code Helper', 'pid 789']),
    ),
    for (final trouble in [
      ClearTrouble.unityLocked,
      ClearTrouble.unsafePath,
      ClearTrouble.checkFailed,
      ClearTrouble.unreadable,
    ])
      'Unity project, ${trouble.name}': _clearDialog(project, refused(trouble)),
    'Unity project, cleared': _clearDialog(
      project,
      _run(ClearPhase.done, files: 48112, freed: 9100000000),
    ),
    'Unity project, stopped': _clearDialog(
      project,
      _run(ClearPhase.stopped, files: 1022, freed: 33000000),
    ),
    'clearing, looking': _clearDialog(folder, _run(ClearPhase.checking)),
    'clearing': _clearDialog(folder, _run(ClearPhase.running, files: 12840)),
    'clearing, one program in the way': _clearDialog(
      folder,
      _run(ClearPhase.inUse, usedBy: ['node']),
    ),
    'clearing, programs in the way': _clearDialog(
      folder,
      _run(ClearPhase.inUse, usedBy: ['node', 'python3.12', 'pid 789']),
    ),
    'clearing, nobody knows who uses it': _clearDialog(
      folder,
      refused(ClearTrouble.checkFailed),
    ),
    'clearing, not that folder': _clearDialog(
      folder,
      refused(ClearTrouble.unsafePath),
    ),
    'cleared': _clearDialog(
      folder,
      _run(
        ClearPhase.done,
        files: 48112,
        freed: 19800000000,
        leftBehind: 1203,
        reasons: const {'permission', 'busy', 'otherVolume', 'unsafe', 'x'},
      ),
    ),
    'cleared, but how much': _clearDialog(
      folder,
      _run(ClearPhase.done, files: 21),
    ),
    'cleared, packages kept': _clearDialog(
      npx,
      _run(ClearPhase.done, freed: 33000000, skipped: 2, usedBy: ['node']),
    ),
    'stopped': _clearDialog(
      folder,
      _run(ClearPhase.stopped, files: 1022, freed: 33000000),
    ),
    'stopped before anything': _clearDialog(folder, _run(ClearPhase.stopped)),
    'Gradle, idle': _clearDialog(
      gradle,
      _run(ClearPhase.inUse, canStopGradle: true),
    ),
    'Gradle, building': _clearDialog(
      gradle,
      refused(ClearTrouble.gradleBuilding),
    ),
    'Gradle, stopping': _clearDialog(gradle, _run(ClearPhase.stoppingGradle)),
    'Gradle, one stays': _clearDialog(
      gradle,
      refused(ClearTrouble.gradleStays, usedBy: ['Kotlin']),
    ),
    'Gradle, both stay': _clearDialog(
      gradle,
      refused(ClearTrouble.gradleStays, usedBy: ['Gradle', 'Kotlin']),
    ),
    'photo analysis, every copy in use': _clearDialog(
      copies,
      _run(ClearPhase.inUse),
    ),
    'photo analysis, one copy kept': _clearDialog(
      copies,
      _run(ClearPhase.done, files: 5210, freed: 47900000000, skipped: 1),
    ),
    'photo analysis, copies kept': _clearDialog(
      copies,
      _run(ClearPhase.done, files: 5210, freed: 47800000000, skipped: 3),
    ),
    'photo analysis, while macOS asks': _clearDialog(
      copies,
      ClearRun.forTesting(
        entryId: _photoAnalysis,
        phase: ClearPhase.checking,
        isAsking: true,
      ),
    ),
    'photo analysis, not readable': _clearDialog(
      copies,
      refused(ClearTrouble.unreadable),
    ),
    'old versions, every one in use': _clearDialog(
      versions,
      _run(ClearPhase.inUse, usedBy: ['2.1.355']),
    ),
    'old versions, one kept': _clearDialog(
      versions,
      _run(ClearPhase.done, files: 2, freed: 660000000, skipped: 1),
    ),
    'old versions, some kept': _clearDialog(
      versions,
      _run(ClearPhase.done, files: 1, freed: 330000000, skipped: 3),
    ),
    'old versions, many kept': _clearDialog(
      versions,
      _run(ClearPhase.done, files: 1, freed: 330000000, skipped: 5),
    ),
    'old versions, nobody knows the current one': _clearDialog(
      versions,
      refused(ClearTrouble.currentUnknown),
    ),
    'Chrome is running': _clearDialog(
      chrome,
      _run(ClearPhase.inUse, usedBy: ['Google Chrome']),
    ),
    // The old folder of Camoufox while sessions of the paid mode of
    // Camoucat may be in it.
    'Camoufox, not a cache alone': _clearDialog(
      FolderSubject(entryOf('camoufox')!, 670000000),
      ClearRun.forTesting(
        entryId: 'camoufox',
        phase: ClearPhase.refused,
        trouble: ClearTrouble.holdsData,
      ),
    ),
    'clear Docker?': _clearDialog(docker),
    'clear only images?': _clearDialog(
      DockerPruneSubject(_dockerWith(dangling: 1300000000).usage),
    ),
    'clear only the cache?': _clearDialog(
      DockerPruneSubject(_dockerWith(cache: 400000000).usage),
    ),
    'clearing Docker': _clearDialog(docker, _run(ClearPhase.running)),
    'cleared Docker': _clearDialog(
      docker,
      _run(ClearPhase.done, freed: 1500000000),
    ),
    'Docker failed': _clearDialog(docker, refused(ClearTrouble.dockerFailed)),
    'delete an image?': _clearDialog(single),
    'delete an image with names?': _clearDialog(image),
    'image, looking': _clearDialog(image, _run(ClearPhase.checking)),
    'image, deleting': _clearDialog(image, _run(ClearPhase.running)),
    'image, a container needs it': _clearDialog(
      image,
      _run(ClearPhase.inUse, usedBy: ['acme-shop-web-1']),
    ),
    'image, containers need it, one name gone': _clearDialog(
      image,
      _run(
        ClearPhase.inUse,
        usedBy: ['acme-shop-web-1', 'acme-shop-web-2'],
        removedNames: ['acme-shop-web:latest'],
      ),
    ),
    for (final trouble in [
      ClearTrouble.dockerSilent,
      ClearTrouble.imageChanged,
      ClearTrouble.imageRefused,
      ClearTrouble.dockerFailed,
    ])
      'image, ${trouble.name}': _clearDialog(
        image,
        refused(
          trouble,
          removedNames: ['acme-shop-web:latest', 'acme-shop-web:old'],
        ),
      ),
    for (final freed in [2900000000, 20000, null])
      'image deleted, $freed': _clearDialog(
        single,
        _run(ClearPhase.done, freed: freed),
      ),
  };
}();

// --- Notices -------------------------------------------------------------------------

TourStop _notices(List<Notice Function()> says) => (tester, size) {
  final controller = NoticeController();
  addTearDown(controller.dispose);
  says.forEach(controller.show);
  return pumpInWindow(
    tester,
    Align(
      alignment: Alignment.topRight,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 16, 0),
        child: NoticeHost(controller: controller),
      ),
    ),
    size: size,
  );
};

/// What is delivered as notifications too, by name.
final Map<String, AppNotice Function()> sampleNotices = {
  for (final prompt in [
    for (final level in InterventionLevel.values)
      ...MindfulPromptTemplates.getPromptsByLevel(level),
  ])
    prompt.id: () => reminderNotice(
      prompt,
      'Google Chrome',
      const Duration(minutes: 30, seconds: 14),
    ),
  'cue': () => AppNotice(
    kind: 'cue',
    title: UiStrings.timeInApp('Google Chrome', const Duration(minutes: 12)),
  ),
  for (final achievement in [
    'Focus Starter: 5 focus sessions!',
    'Focus Master: 10 focus sessions!',
    'Deep Worker: 2 hours of focus today!',
    'Focus Legend: 20+ session streak!',
  ])
    achievement: () => AppNotice(
      kind: 'achievement',
      title: UiStrings.newAchievement,
      body: UiStrings.sentences([
        UiStrings.focusStreak(5),
        UiStrings.achievement(achievement),
      ]),
    ),
  'session finished': () => AppNotice(
    kind: 'session',
    title: FocusStrings.finishedTitle(FocusType.deepWork),
    body: FocusStrings.finishedBody(const Duration(hours: 2), 95),
  ),
  'session finished without score': () => AppNotice(
    kind: 'session',
    title: FocusStrings.finishedTitle(FocusType.study),
    body: FocusStrings.finishedBody(const Duration(minutes: 45), null),
  ),
  'session stopped': () => AppNotice(
    kind: 'session',
    title: FocusStrings.stoppedTitle(FocusType.creative),
    body: FocusStrings.endedBySleep(_now),
  ),
  'plan due': () => AppNotice(
    kind: 'plan',
    title: FocusStrings.planDueTitle(FocusType.pomodoro),
    body: FocusStrings.planDueBody,
  ),
  'plan saved': () => AppNotice(kind: 'cue', title: FocusStrings.planSaved),
  'limit near': () => AppNotice(
    kind: 'limit',
    title: MenuBarStrings.limitNearTitle('Google Chrome'),
    body: MenuBarStrings.limitNearBody(const Duration(minutes: 11)),
  ),
  'limit reached': () => AppNotice(
    kind: 'limit',
    title: MenuBarStrings.limitOverTitle('Google Chrome'),
    body: MenuBarStrings.limitOverBody(Duration.zero),
  ),
  'limit passed': () => AppNotice(
    kind: 'limit',
    title: MenuBarStrings.limitOverTitle('Google Chrome'),
    body: MenuBarStrings.limitOverBody(const Duration(minutes: 21)),
  ),
  'notifications off': () => AppNotice(
    kind: 'achievement',
    title: MenuBarStrings.notificationsOffTitle,
    body: MenuBarStrings.notificationsOffBody,
  ),
};

final Map<String, TourStop> _noticeStops = {
  for (final MapEntry(key: name, value: say) in sampleNotices.entries)
    'notice, $name': _notices([() => noticeInWindow(say())]),
};
