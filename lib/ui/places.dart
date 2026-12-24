import 'package:flutter/material.dart';
import 'day_view.dart';
import 'focus_view.dart';
import 'month_view.dart';
import 'rules_view.dart';
import 'shell.dart';
import 'volume_view.dart';
import 'week_view.dart';

/// Where the header can take you. The background place has no header button;
/// the line under "App đã dùng" in the Day view opens it.
enum AppPlace {
  day,
  week,
  month,
  rules,
  focus,
  background;

  /// Whether the place keeps its state while another one is open. Rules load
  /// their data only once, so they are built again on every visit; otherwise
  /// they would show old groups after a change in the Day view. The
  /// background place takes a fresh sample on every visit the same way, and
  /// its Volume tab measures afresh; which tab is open survives in
  /// [BackgroundTabs.current].
  bool get staysAlive => this != rules && this != background;

  /// What the place shows.
  Widget build(BuildContext context) => switch (this) {
    day => const _Day(),
    week => const _Week(),
    month => const _Month(),
    rules => RulesView(today: AppShell.of(context).today),
    focus => const FocusPlace(),
    background => const BackgroundTabs(),
  };
}

class _Day extends StatelessWidget {
  const _Day();

  @override
  Widget build(BuildContext context) {
    final shell = AppShell.of(context);
    final days = shell.today;
    return ListenableBuilder(
      listenable: days,
      builder: (context, _) {
        final day = days.shownDay;
        final previous = days.history?.before(day ?? days.history!.today);
        final next = day == null ? null : days.history?.after(day);
        return DayView(
          data: days.shown,
          clock: days.clock,
          steps: DaySteps(
            onPrevious: previous == null ? null : () => days.show(previous),
            onNext: next == null ? null : () => days.show(next),
            onToday: day == null ? null : () => days.show(null),
          ),
          onChangeGroup: (app, group) => days.setGroup(app, group, day: day),
          onSetLimit: () => shell.go(AppPlace.rules),
        );
      },
    );
  }
}

class _Week extends StatelessWidget {
  const _Week();

  @override
  Widget build(BuildContext context) {
    final shell = AppShell.of(context);
    return ListenableBuilder(
      listenable: shell.today,
      builder: (context, _) =>
          WeekView(history: shell.today.history, onOpenDay: shell.openDay),
    );
  }
}

class _Month extends StatelessWidget {
  const _Month();

  @override
  Widget build(BuildContext context) {
    final shell = AppShell.of(context);
    return ListenableBuilder(
      listenable: shell.today,
      builder: (context, _) =>
          MonthView(history: shell.today.history, onOpenDay: shell.openDay),
    );
  }
}
