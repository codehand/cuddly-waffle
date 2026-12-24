import 'package:flutter/material.dart';
import '../models/focus_streak.dart';
import 'controls.dart';
import 'day_model.dart';
import 'focus_controller.dart';
import 'focus_controls.dart';
import 'focus_strings.dart';
import 'ui_theme.dart';

/// What came out of the plan dialog.
class PlanDialogResult {
  const PlanDialogResult({
    required this.type,
    required this.length,
    required this.startAt,
  }) : deleted = false;

  const PlanDialogResult.deleted()
    : deleted = true,
      type = FocusType.pomodoro,
      length = Duration.zero,
      startAt = null;

  final bool deleted;
  final FocusType type;
  final Duration length;
  final DateTime? startAt;
}

/// Plans a session for later today or tomorrow, or edits a planned one.
/// Pops with a [PlanDialogResult], or with nothing when cancelled.
class PlanSessionDialog extends StatefulWidget {
  const PlanSessionDialog({
    super.key,
    required this.now,
    this.initialType = FocusType.pomodoro,
    this.initialFreeMinutes = 30,
    this.planned,
  });

  final DateTime now;
  final FocusType initialType;
  final int initialFreeMinutes;

  /// The planned session being edited; null when making a new one.
  final FocusSession? planned;

  /// Reads "16:00", "1600" or a bare "16" as minutes after midnight, or
  /// null when the text is not a time of day.
  static int? parseTime(String text) {
    final match = RegExp(
      r'^\s*(\d{1,2})(?:[:.hg]?\s*(\d{2}))?\s*$',
    ).firstMatch(text);
    if (match == null) return null;
    final hour = int.parse(match.group(1)!);
    final minute = match.group(2) == null ? 0 : int.parse(match.group(2)!);
    if (hour > 23 || minute > 59) return null;
    return hour * 60 + minute;
  }

  @override
  State<PlanSessionDialog> createState() => _PlanSessionDialogState();
}

class _PlanSessionDialogState extends State<PlanSessionDialog> {
  late FocusType _type;
  late int _freeMinutes;
  late bool _tomorrow;
  final TextEditingController _timeText = TextEditingController();

  /// Minutes after midnight, or null while the typed time makes no sense.
  int? _minuteOfDay;

  @override
  void initState() {
    super.initState();
    final planned = widget.planned;
    if (planned == null) {
      _type = widget.initialType;
      _freeMinutes = widget.initialFreeMinutes;
      // The next quarter of an hour at least a quarter of an hour away.
      final at = widget.now.add(const Duration(minutes: 15));
      final minute = ((at.hour * 60 + at.minute) / 15).ceil() * 15;
      _tomorrow = minute >= 24 * 60;
      _minuteOfDay = _tomorrow ? 9 * 60 : minute;
    } else {
      _type = planned.type;
      final length = planned.targetDuration ?? const Duration(minutes: 30);
      _freeMinutes = focusKindLengths[_type] == null ? length.inMinutes : 30;
      _tomorrow = startOfDay(planned.startTime) != startOfDay(widget.now);
      _minuteOfDay = planned.startTime.hour * 60 + planned.startTime.minute;
    }
    _timeText.text = _clockText(_minuteOfDay!);
    _timeText.addListener(_readTypedTime);
  }

  @override
  void dispose() {
    _timeText.dispose();
    super.dispose();
  }

  static String _clockText(int minuteOfDay) {
    final hour = (minuteOfDay ~/ 60).toString().padLeft(2, '0');
    final minute = (minuteOfDay % 60).toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  void _readTypedTime() {
    final parsed = PlanSessionDialog.parseTime(_timeText.text);
    if (parsed != _minuteOfDay) setState(() => _minuteOfDay = parsed);
  }

  Duration get _length => _type == FocusType.general
      ? Duration(minutes: _freeMinutes)
      : focusKindLengths[_type]!;

  DateTime? get _startAt {
    final minuteOfDay = _minuteOfDay;
    if (minuteOfDay == null) return null;
    final day = _tomorrow ? startOfNextDay(widget.now) : startOfDay(widget.now);
    return day.add(Duration(minutes: minuteOfDay));
  }

  bool get _isInFuture => _startAt?.isAfter(widget.now) ?? false;

  void _step(int minutes) {
    final current = _minuteOfDay;
    if (current == null) return;
    final moved = (current + minutes).clamp(0, 24 * 60 - 15);
    // Writing the text also parses it back into _minuteOfDay.
    _timeText.text = _clockText(moved);
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: UiColors.surface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    child: Container(
      width: 400,
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(FocusStrings.planTitle, style: UiText.title),
          ),
          const SizedBox(height: 14),
          FocusKindPills(
            selected: _type,
            freeMinutes: _freeMinutes,
            onSelected: (kind) => setState(() => _type = kind),
          ),
          if (_type == FocusType.general) ...[
            const SizedBox(height: 12),
            FocusLengthStepper(
              minutes: _freeMinutes,
              onChanged: (minutes) => setState(() => _freeMinutes = minutes),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(FocusStrings.planTimeLabel, style: UiText.medium),
              SegmentedControl<bool>(
                options: {
                  false: FocusStrings.today,
                  true: FocusStrings.tomorrow,
                },
                selected: _tomorrow,
                onSelected: (value) => setState(() => _tomorrow = value),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              UiButton.ghost(
                '− 15',
                semanticLabel: FocusStrings.earlier15,
                onPressed: (_minuteOfDay ?? 0) == 0 ? null : () => _step(-15),
              ),
              const SizedBox(width: 8),
              Semantics(
                container: true,
                label: FocusStrings.timeFieldLabel,
                child: SizedBox(
                  width: 76,
                  child: TextField(
                    controller: _timeText,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.datetime,
                    style: UiText.semibold.copyWith(fontSize: 16),
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 9,
                      ),
                      hintText: '16:00',
                      hintStyle: UiText.semibold.copyWith(
                        fontSize: 16,
                        color: UiColors.muted,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: UiColors.line),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(
                          color: UiColors.ink,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              UiButton.ghost(
                '+ 15',
                semanticLabel: FocusStrings.later15,
                onPressed: _minuteOfDay == null || _minuteOfDay! >= 24 * 60 - 15
                    ? null
                    : () => _step(15),
              ),
            ],
          ),
          if (_minuteOfDay == null || !_isInFuture) ...[
            const SizedBox(height: 6),
            Text(
              _minuteOfDay == null
                  ? FocusStrings.timeInvalid
                  : FocusStrings.timeInPast,
              style: UiText.small,
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              UiButton.ghost(
                FocusStrings.cancel,
                onPressed: () => Navigator.of(context).pop(),
              ),
              const Spacer(),
              if (widget.planned != null) ...[
                UiButton.ghost(
                  FocusStrings.delete,
                  onPressed: () => Navigator.of(
                    context,
                  ).pop(const PlanDialogResult.deleted()),
                ),
                const SizedBox(width: 10),
              ],
              UiButton.primary(
                FocusStrings.save,
                onPressed: !_isInFuture
                    ? null
                    : () => Navigator.of(context).pop(
                        PlanDialogResult(
                          type: _type,
                          length: _length,
                          startAt: _startAt,
                        ),
                      ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
