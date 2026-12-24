import 'package:flutter/material.dart';
import '../models/focus_streak.dart';
import '../services/app_clock.dart';
import 'controls.dart';
import 'day_model.dart';
import 'day_strip.dart';
import 'focus_controller.dart';
import 'focus_controls.dart';
import 'focus_plan_dialog.dart';
import 'focus_strings.dart';
import 'headline.dart';
import 'notices.dart';
import 'places.dart';
import 'shell.dart';
import 'tabular_text.dart';
import 'ui_app.dart';
import 'ui_theme.dart';

/// The focus place, wired to the window around it.
class FocusPlace extends StatelessWidget {
  const FocusPlace({super.key});

  @override
  Widget build(BuildContext context) {
    final shell = AppShell.of(context);
    return FocusView(
      controller: FocusUiController.instance,
      onBackToDay: () => shell.go(AppPlace.day),
      showNotice: shell.notices.show,
    );
  }
}

/// Choosing a session, the running session, and the short result after it.
///
/// It takes everything through its constructor, so tests can drive it.
class FocusView extends StatelessWidget {
  const FocusView({
    super.key,
    required this.controller,
    required this.onBackToDay,
    this.showNotice,
    this.loadSetup,
  });

  final FocusUiController controller;
  final VoidCallback onBackToDay;
  final void Function(Notice Function() say)? showNotice;

  /// Stands in for [FocusSetup.load] in tests.
  final Future<FocusSetup> Function()? loadSetup;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final session = controller.session;
      if (session != null) {
        return _RunningScreen(controller: controller, session: session);
      }
      final ended = controller.lastEnded;
      if (ended != null) {
        return _ResultScreen(
          session: ended,
          endedBySleep: controller.lastEndedBySleep,
          onBackToDay: () {
            controller.clearResult();
            onBackToDay();
          },
          onNewSession: controller.clearResult,
        );
      }
      return _Chooser(
        key: ValueKey(controller.generation),
        controller: controller,
        loadSetup: loadSetup ?? FocusSetup.load,
        showNotice: showNotice,
      );
    },
  );
}

// --- Choosing a session ----------------------------------------------------

class _Chooser extends StatefulWidget {
  const _Chooser({
    super.key,
    required this.controller,
    required this.loadSetup,
    required this.showNotice,
  });

  final FocusUiController controller;
  final Future<FocusSetup> Function() loadSetup;
  final void Function(Notice Function() say)? showNotice;

  @override
  State<_Chooser> createState() => _ChooserState();
}

class _ChooserState extends State<_Chooser> {
  FocusSetup? _setup;

  @override
  void initState() {
    super.initState();
    widget.loadSetup().then((setup) {
      if (mounted) setState(() => _setup = setup);
    });
  }

  Future<void> _start() => _setup!.start(widget.controller.service);

  Future<void> _startPlanned(FocusSession plan) async {
    final setup = _setup!;
    await setup.save();
    widget.controller.clearDuePlan();
    await widget.controller.service.startPlannedSession(
      plan,
      allowedApps: setup.allowedApps,
      blockedApps: setup.blockedApps,
    );
  }

  Future<void> _skipPlanned(FocusSession plan) async {
    widget.controller.clearDuePlan();
    await widget.controller.service.deleteSession(plan.id);
    final setup = await widget.loadSetup();
    if (mounted) setState(() => _setup = setup);
  }

  Future<void> _planForLater() async {
    final setup = _setup!;
    final choice = await showUiDialog<PlanDialogResult>(
      context,
      builder: (context) => PlanSessionDialog(
        now: AppClock.now(),
        initialType: setup.type,
        initialFreeMinutes: setup.freeMinutes,
      ),
    );
    if (choice == null || choice.deleted) return;
    await widget.controller.service.planFocusSession(
      type: choice.type,
      targetDuration: choice.length,
      startAt: choice.startAt!,
    );
    widget.showNotice?.call(
      () => Notice(kind: NoticeKind.cue, title: FocusStrings.planSaved),
    );
  }

  void _toggleApp(String app) {
    final setup = _setup!;
    final chosen = [...setup.chosenApps];
    chosen.contains(app) ? chosen.remove(app) : chosen.add(app);
    setState(() => _setup = setup.copyWith(chosenApps: chosen));
  }

  @override
  Widget build(BuildContext context) {
    final setup = _setup;
    if (setup == null) return const SizedBox.expand();

    // A plan that came due while this screen was already built appears
    // through the controller.
    final duePlans = {
      for (final plan in setup.duePlans) plan.id: plan,
      for (final plan in widget.controller.duePlans) plan.id: plan,
    }.values.toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: double.infinity),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(FocusStrings.chooserEyebrow, style: UiText.eyebrow),
            const SizedBox(height: 6),
            Headline([HeadlinePart(FocusStrings.chooserHeadline)]),
            const SizedBox(height: 26),
            for (final plan in duePlans) ...[
              _DuePlanBanner(
                plan: plan,
                onStart: () => _startPlanned(plan),
                onSkip: () => _skipPlanned(plan),
              ),
              const SizedBox(height: 14),
            ],
            Semantics(
              header: true,
              child: Text(
                FocusStrings.sessionKindLabel,
                style: UiText.semibold,
              ),
            ),
            const SizedBox(height: 10),
            FocusKindPills(
              selected: setup.type,
              freeMinutes: setup.freeMinutes,
              onSelected: (kind) =>
                  setState(() => _setup = setup.copyWith(type: kind)),
            ),
            if (setup.type == FocusType.general) ...[
              const SizedBox(height: 12),
              FocusLengthStepper(
                minutes: setup.freeMinutes,
                onChanged: (minutes) => setState(
                  () => _setup = setup.copyWith(freeMinutes: minutes),
                ),
              ),
            ],
            const SizedBox(height: 26),
            Semantics(
              header: true,
              child: Text(
                FocusStrings.distractingAppsTitle,
                style: UiText.semibold,
              ),
            ),
            const SizedBox(height: 10),
            SegmentedControl<bool>(
              semanticLabel: FocusStrings.distractingAppsTitle,
              options: {
                false: FocusStrings.modeChosen,
                true: FocusStrings.modeAllOthers,
              },
              selected: setup.allowMode,
              onSelected: (value) =>
                  setState(() => _setup = setup.copyWith(allowMode: value)),
            ),
            const SizedBox(height: 6),
            Text(
              setup.allowMode
                  ? FocusStrings.modeAllOthersHint
                  : FocusStrings.modeChosenHint,
              style: UiText.small,
            ),
            const SizedBox(height: 10),
            if (setup.appOptions.isEmpty)
              Text(FocusStrings.noAppsToOffer, style: UiText.muted)
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final app in setup.appOptions)
                    FocusPill(
                      label: app,
                      selected: setup.chosenApps.contains(app),
                      semanticLabel: FocusStrings.appToggle(
                        app,
                        setup.chosenApps.contains(app) != setup.allowMode,
                      ),
                      onTap: () => _toggleApp(app),
                    ),
                ],
              ),
            const SizedBox(height: 8),
            Text(
              setup.chosenApps.isEmpty
                  ? FocusStrings.noAppsChosen
                  : FocusStrings.noBlocking,
              style: UiText.small,
            ),
            const SizedBox(height: 26),
            Row(
              children: [
                UiButton.primary(
                  FocusStrings.start,
                  semanticLabel: FocusStrings.startLabel(
                    setup.type,
                    setup.length,
                  ),
                  onPressed: _start,
                ),
                const SizedBox(width: 14),
                UiButton.ghost(
                  FocusStrings.planForLater,
                  onPressed: _planForLater,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DuePlanBanner extends StatelessWidget {
  const _DuePlanBanner({
    required this.plan,
    required this.onStart,
    required this.onSkip,
  });

  final FocusSession plan;
  final VoidCallback onStart;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    constraints: const BoxConstraints(maxWidth: 620),
    decoration: BoxDecoration(
      color: UiColors.surface,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            FocusStrings.planDueBanner(plan.type, plan.startTime),
            style: UiText.medium,
          ),
        ),
        const SizedBox(width: 12),
        UiButton.ghost(FocusStrings.skipPlanned, onPressed: onSkip),
        const SizedBox(width: 8),
        UiButton.ghost(
          FocusStrings.startPlanned(plan.type),
          onPressed: onStart,
        ),
      ],
    ),
  );
}

// --- The running session ---------------------------------------------------

class _RunningScreen extends StatelessWidget {
  const _RunningScreen({required this.controller, required this.session});

  final FocusUiController controller;
  final FocusSession session;

  @override
  Widget build(BuildContext context) => Container(
    color: UiColors.ink,
    child: ValueListenableBuilder(
      valueListenable: controller.clock,
      builder: (context, now, _) {
        final breaks = controller.breaks;
        final pausedLive = session.pausedAt == null
            ? Duration.zero
            : now.difference(session.pausedAt!);
        final target = session.targetDuration;
        final expectedEnd = target == null
            ? now
            : session.startTime.add(
                target + session.pausedDuration + pausedLive,
              );
        final range = TimeSpan(
          session.startTime,
          expectedEnd.isAfter(now) ? expectedEnd : now,
        );
        return LayoutBuilder(
          builder: (context, constraints) => Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
            child: _content(now, range, breaks, constraints.maxWidth < 620),
          ),
        );
      },
    ),
  );

  Widget _content(
    DateTime now,
    TimeSpan range,
    List<FocusBreak> breaks,
    bool isNarrow,
  ) {
    final remaining = controller.remainingAt(now);
    final slept = breaks
        .where((gap) => gap.machineSlept)
        .fold(Duration.zero, (sum, gap) => sum + gap.duration);
    final pausedByHand =
        session.pausedDuration -
        slept +
        (session.pausedAt == null
            ? Duration.zero
            : now.difference(session.pausedAt!));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              FocusStrings.runningEyebrow(
                session.type,
                session.targetDuration ?? session.actualFocusTime,
              ),
              style: UiText.eyebrow.copyWith(color: UiColors.sessionMuted),
            ),
            const SizedBox(height: 22),
            Semantics(
              container: true,
              liveRegion: session.isPaused,
              label: session.isPaused
                  ? FocusStrings.pausedNow
                  : FocusStrings.remainingLabel(remaining),
              child: ExcludeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TabularText(
                      FocusStrings.clockDuration(remaining),
                      style: UiText.semibold.copyWith(
                        fontSize: isNarrow ? 76 : 104,
                        height: 1,
                        letterSpacing: -0.045 * (isNarrow ? 76 : 104),
                        color: UiColors.surface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _underClockLine(),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 38),
            DayStrip(
              height: 64,
              palette: StripPalette.dark,
              showAxis: false,
              range: range,
              blocks: sessionStripBlocks(session, until: now, breaks: breaks),
              now: now,
              semanticLabel: FocusStrings.sessionStripLabel(
                session.distractionCount,
              ),
            ),
            const SizedBox(height: 7),
            StripAxis(
              range: range,
              palette: StripPalette.dark,
              step: _axisStep(range.duration),
              labelOf: (time) =>
                  FocusStrings.minuteAxis(time.difference(range.start)),
              keepInside: true,
            ),
            const SizedBox(height: 12),
            Text(
              _distractionLine(),
              style: UiText.body.copyWith(color: UiColors.sessionMuted),
            ),
            if (pausedByHand > Duration.zero)
              Text(
                FocusStrings.pausedFor(pausedByHand),
                style: UiText.body.copyWith(color: UiColors.sessionMuted),
              ),
            if (slept > Duration.zero)
              Text(
                FocusStrings.machineSlept(slept),
                style: UiText.body.copyWith(color: UiColors.sessionMuted),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (session.isPaused)
                UiButton.primary(
                  FocusStrings.resume,
                  onDark: true,
                  onPressed: controller.service.resumeCurrentSession,
                )
              else
                UiButton.primary(
                  FocusStrings.pause,
                  onDark: true,
                  onPressed: controller.service.pauseCurrentSession,
                ),
              UiButton.ghost(
                FocusStrings.end,
                onDark: true,
                onPressed: controller.service.endCurrentSession,
              ),
              if (session.distractionsTracked)
                Text(
                  session.allowedApps.isNotEmpty
                      ? FocusStrings.allExceptAllowed(session.allowedApps)
                      : FocusStrings.countsAsDistraction(session.blockedApps),
                  style: UiText.body.copyWith(color: UiColors.sessionMuted),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _underClockLine() {
    if (session.isPaused) {
      return Text(
        FocusStrings.pausedNow,
        style: UiText.semibold.copyWith(color: UiColors.surface),
      );
    }
    return Text.rich(
      TextSpan(
        style: UiText.body.copyWith(color: UiColors.surface),
        children: [
          for (final (mark, text) in markedParts(
            FocusStrings.remaining(controller.frontApp),
          ))
            TextSpan(
              text: text,
              style: mark == null ? null : UiText.weightOnly(FontWeight.w700),
            ),
        ],
      ),
    );
  }

  String _distractionLine() {
    if (!session.distractionsTracked) return FocusStrings.notTracked;
    if (session.distractionCount == 0) return FocusStrings.noDistractionsYet;
    final apps = <String>{
      for (final visit in session.distractions) visit.appName,
    };
    return FocusStrings.distractionLine(
      session.distractionCount,
      apps,
      session.distractedTime,
    );
  }

  static Duration _axisStep(Duration total) {
    for (final minutes in const [5, 10, 15, 30, 60]) {
      if (total.inMinutes / minutes <= 6) return Duration(minutes: minutes);
    }
    return const Duration(hours: 1);
  }
}

// --- After a session --------------------------------------------------------

class _ResultScreen extends StatelessWidget {
  const _ResultScreen({
    required this.session,
    required this.endedBySleep,
    required this.onBackToDay,
    required this.onNewSession,
  });

  final FocusSession session;
  final bool endedBySleep;
  final VoidCallback onBackToDay;
  final VoidCallback onNewSession;

  @override
  Widget build(BuildContext context) {
    final target = session.targetDuration;
    final reached =
        session.state == FocusSessionState.completed &&
        target != null &&
        session.actualFocusTime >= target;
    final lines = <String>[
      if (reached)
        FocusStrings.reachedTarget(target)
      else if (endedBySleep && session.endTime != null)
        FocusStrings.endedBySleep(session.endTime!)
      else
        FocusStrings.endedEarly,
      if (!session.distractionsTracked)
        FocusStrings.resultNoScore
      else if (session.distractionCount == 0)
        FocusStrings.resultNoDistractions
      else
        FocusStrings.distractionLine(session.distractionCount, {
          for (final visit in session.distractions) visit.appName,
        }, session.distractedTime),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: double.infinity),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(FocusStrings.resultEyebrow, style: UiText.eyebrow),
            const SizedBox(height: 6),
            Headline(FocusStrings.resultHeadline(session.actualFocusTime)),
            const SizedBox(height: 18),
            if (session.distractionsTracked)
              Text(
                FocusStrings.resultScore(session.productivityScore.round()),
                style: UiText.title,
              ),
            const SizedBox(height: 4),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(line, style: UiText.muted),
              ),
            const SizedBox(height: 24),
            Row(
              children: [
                UiButton.primary(
                  FocusStrings.backToDay,
                  onPressed: onBackToDay,
                ),
                const SizedBox(width: 14),
                UiButton.ghost(
                  FocusStrings.newSession,
                  onPressed: onNewSession,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
