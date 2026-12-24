import 'dart:async';
import 'package:flutter/material.dart';
import 'controls.dart';
import 'ui_strings.dart';
import 'ui_theme.dart';

/// What a [Notice] is about.
enum NoticeKind { cue, reminder, achievement }

/// A short message in the corner of the window that goes away by itself.
class Notice {
  const Notice({
    required this.kind,
    required this.title,
    this.message,
    this.suggestions = const [],
    this.duration = const Duration(seconds: 4),
    this.replaces,
  });

  final NoticeKind kind;
  final String title;
  final String? message;
  final List<String> suggestions;

  /// How long it stays.
  final Duration duration;

  /// A notice takes the place of the one with the same key. Without a key, a
  /// cue or reminder replaces the last one of its kind.
  final String? replaces;

  bool _takesPlaceOf(Notice other) => replaces == null
      ? kind == other.kind && kind != NoticeKind.achievement
      : replaces == other.replaces;
}

/// A notice on screen. It is put into words whenever it is drawn, so that it
/// follows a change of the language.
class ShownNotice {
  ShownNotice._(this._say);

  final Notice Function() _say;
  Notice get notice => _say();
}

/// The notices on screen. Get it from AppShell.of(context).notices.
class NoticeController extends ChangeNotifier {
  static const int _limit = 3;

  final List<ShownNotice> _notices = [];
  List<ShownNotice> get notices => List.unmodifiable(_notices);

  void show(Notice Function() say) {
    final notice = say();
    _notices.removeWhere((other) => notice._takesPlaceOf(other.notice));
    _notices.add(ShownNotice._(say));
    if (_notices.length > _limit) _notices.removeAt(0);
    notifyListeners();
  }

  void dismiss(ShownNotice notice) {
    if (_notices.remove(notice)) notifyListeners();
  }
}

/// Shows the notices of [controller]; the shell puts it above every view.
class NoticeHost extends StatelessWidget {
  const NoticeHost({super.key, required this.controller});

  final NoticeController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final shown in controller.notices)
          _NoticeCard(
            key: ObjectKey(shown),
            notice: shown.notice,
            onDismiss: () => controller.dismiss(shown),
          ),
      ],
    ),
  );
}

class _NoticeCard extends StatefulWidget {
  const _NoticeCard({super.key, required this.notice, required this.onDismiss});

  final Notice notice;
  final VoidCallback onDismiss;

  @override
  State<_NoticeCard> createState() => _NoticeCardState();
}

class _NoticeCardState extends State<_NoticeCard> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer(widget.notice.duration, widget.onDismiss);
  }

  @override
  Widget build(BuildContext context) {
    final notice = widget.notice;
    final message = notice.message;
    final isCue = notice.kind == NoticeKind.cue;

    final card = Container(
      constraints: BoxConstraints(maxWidth: 340, minWidth: isCue ? 0 : 340),
      margin: const EdgeInsets.only(bottom: 10),
      padding: isCue
          ? const EdgeInsets.symmetric(horizontal: 14, vertical: 9)
          : const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: UiColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: UiColors.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40121722),
            offset: Offset(0, 14),
            blurRadius: 30,
            spreadRadius: -12,
          ),
        ],
      ),
      child: isCue
          ? Text(notice.title, style: UiText.medium)
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(notice.title, style: UiText.title.copyWith(fontSize: 16)),
                if (message != null) ...[
                  const SizedBox(height: 3),
                  Text(message, style: UiText.muted),
                ],
                if (notice.suggestions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  for (final suggestion in notice.suggestions)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      decoration: const BoxDecoration(
                        border: Border(top: BorderSide(color: UiColors.line)),
                      ),
                      child: Text(suggestion, style: UiText.body),
                    ),
                ],
                const SizedBox(height: 12),
                UiButton.ghost(
                  UiStrings.understood,
                  onPressed: widget.onDismiss,
                ),
              ],
            ),
    );

    // Time stands still while the pointer is on the card, so that nobody has
    // to race it.
    return MouseRegion(
      onEnter: (_) => _timer?.cancel(),
      onExit: (_) => _startTimer(),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: MediaQuery.disableAnimationsOf(context)
            ? card
            : TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                builder: (context, value, child) => Opacity(
                  opacity: value,
                  child: Transform.translate(
                    offset: Offset(0, -8 * (1 - value)),
                    child: child,
                  ),
                ),
                child: card,
              ),
      ),
    );
  }
}
