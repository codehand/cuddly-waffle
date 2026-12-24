import 'package:flutter/material.dart';
import '../models/focus_streak.dart';
import '../services/app_clock.dart';
import '../services/focus_session_service.dart';
import 'controls.dart';
import 'day_model.dart';
import 'focus_controller.dart';
import 'focus_plan_dialog.dart';
import 'focus_strings.dart';
import 'headline.dart';
import 'shell.dart';
import 'ui_app.dart';
import 'ui_theme.dart';

/// The planned sessions under the Day view: "Sắp tới: Sáng tạo lúc 16:00,
/// 1 giờ", each with its edit and delete buttons.
class UpcomingSessions extends StatelessWidget {
  const UpcomingSessions({
    super.key,
    required this.planned,
    required this.today,
    this.service,
    this.now,
    this.onChanged,
  });

  final PlannedSessions planned;

  /// Midnight of the shown day; a plan on another day says "ngày mai".
  final DateTime today;

  /// The real one when null; tests pass their own.
  final FocusSessionService? service;

  /// The clock the edit dialog starts from; the real one when null.
  final DateTime Function()? now;

  /// Called after an edit or delete. Without it, the day reloads through
  /// the shell.
  final VoidCallback? onChanged;

  static const int _shownAtMost = 3;

  FocusSessionService get _service => service ?? FocusSessionService.instance;

  void _changed(BuildContext context) {
    final refresh = onChanged;
    refresh != null ? refresh() : AppShell.of(context).today.refresh();
  }

  Future<void> _edit(BuildContext context, FocusSession plan) async {
    final time = (now ?? AppClock.now)();
    final choice = await showUiDialog<PlanDialogResult>(
      context,
      builder: (context) => PlanSessionDialog(now: time, planned: plan),
    );
    if (choice == null) return;
    if (choice.deleted) {
      await _service.deleteSession(plan.id);
    } else {
      await _service.updatePlannedSession(
        plan.copyWith(
          type: choice.type,
          targetDuration: choice.length,
          startTime: choice.startAt,
        ),
      );
    }
    if (context.mounted) _changed(context);
  }

  Future<void> _delete(BuildContext context, FocusSession plan) async {
    await _service.deleteSession(plan.id);
    if (context.mounted) _changed(context);
  }

  @override
  Widget build(BuildContext context) {
    if (planned.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final plan in planned.upcoming.take(_shownAtMost))
          _row(context, plan, startOfDay(today)),
      ],
    );
  }

  Widget _row(BuildContext context, FocusSession plan, DateTime today) {
    final length = plan.targetDuration ?? const Duration(minutes: 25);
    final isToday = startOfDay(plan.startTime) == today;
    final line = FocusStrings.planLine(
      plan.type,
      plan.startTime,
      length,
      isToday: isToday,
    );
    final upcoming = FocusStrings.upcoming(
      plan.type,
      plan.startTime,
      length,
      isToday: isToday,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  for (final (mark, text) in markedParts(upcoming))
                    TextSpan(
                      text: text,
                      style: mark == null
                          ? null
                          : UiText.weightOnly(
                              FontWeight.w600,
                            ).copyWith(color: UiColors.ink),
                    ),
                ],
              ),
              style: UiText.muted,
            ),
          ),
          const SizedBox(width: 8),
          UiButton.ghost(
            FocusStrings.edit,
            semanticLabel: FocusStrings.editOf(line),
            onPressed: () => _edit(context, plan),
          ),
          const SizedBox(width: 6),
          UiButton.ghost(
            FocusStrings.delete,
            semanticLabel: FocusStrings.deleteOf(line),
            onPressed: () => _delete(context, plan),
          ),
        ],
      ),
    );
  }
}
