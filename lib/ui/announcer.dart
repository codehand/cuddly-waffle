import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/focus_streak.dart';
import '../models/mindful_prompt.dart';
import '../services/awareness_service.dart';
import '../services/focus_session_service.dart';
import '../services/mindfulness_service.dart';
import '../services/notification_service.dart';
import 'focus_controller.dart';
import 'focus_strings.dart';
import 'notices.dart';
import 'ui_strings.dart';

/// Turns what the services report into notices.
///
/// Each callback of the services has room for one listener, and this is it.
/// Where a notice appears is not decided here: [NotificationService] shows it
/// in the window when that is in front, and as a macOS notification otherwise.
class Announcer {
  Announcer({
    required this.onSessionsChanged,
    required this.isShowingResult,
  });

  /// Called when a focus session has ended.
  final VoidCallback onSessionsChanged;

  /// Whether the result of a session is on screen right now, so that no notice
  /// has to repeat it.
  final bool Function() isShowingResult;

  final MindfulnessService _mindfulness = MindfulnessService.instance;
  final AwarenessService _awareness = AwarenessService.instance;
  final FocusUiController _focus = FocusUiController.instance;
  final NotificationService _notifier = NotificationService.instance;

  /// Streaks and achievements. They come from the same ended session, a moment
  /// before the session itself is reported.
  final List<String Function()> _news = [];
  Timer? _newsTimer;
  String? _announcedId;

  void connect() {
    _announcedId = _focus.lastEnded?.id;
    _mindfulness.onPromptTriggered = (prompt, appName, time) =>
        _notifier.deliver(() => reminderNotice(prompt, appName, time));
    _mindfulness.onVisualCueTriggered = (appName, time) => _notifier.deliver(
      () => AppNotice(
        kind: 'cue',
        title: UiStrings.timeInApp(appName, time),
        replaces: 'cue:$appName',
      ),
    );
    _awareness.onAchievementUnlocked = (achievement) =>
        _addNews(() => UiStrings.achievement(achievement));
    _awareness.onFocusStreakUpdated = (streak) {
      onSessionsChanged();
      if (streak.currentStreak >= 2) {
        _addNews(() => UiStrings.focusStreak(streak.currentStreak));
      }
    };
    _focus.addListener(_checkEnded);
    FocusSessionService.instance.onPlannedSessionDue = offerPlannedSession;
  }

  void disconnect() {
    _newsTimer?.cancel();
    _mindfulness
      ..onPromptTriggered = null
      ..onVisualCueTriggered = null;
    _awareness
      ..onFocusStreakUpdated = null
      ..onAchievementUnlocked = null;
    _focus.removeListener(_checkEnded);
    FocusSessionService.instance.onPlannedSessionDue = null;
  }

  void _addNews(String Function() say) {
    _news.add(say);
    // On its own only if no session is reported right after.
    _newsTimer?.cancel();
    _newsTimer = Timer(const Duration(milliseconds: 500), _deliverNews);
  }

  String Function()? _takeNews() {
    _newsTimer?.cancel();
    if (_news.isEmpty) return null;
    final news = [..._news];
    _news.clear();
    return () => UiStrings.sentences([for (final say in news) say()]);
  }

  void _deliverNews() {
    final news = _takeNews();
    if (news == null) return;
    _notifier.deliver(
      () => AppNotice(
        kind: 'achievement',
        title: UiStrings.newAchievement,
        body: news(),
        opens: 'focus',
      ),
    );
  }

  void _checkEnded() {
    final session = _focus.lastEnded;
    if (session == null || session.id == _announcedId) return;
    _announcedId = session.id;

    final target = session.targetDuration;
    final hasReachedTarget =
        session.state == FocusSessionState.completed &&
        target != null &&
        session.actualFocusTime >= target;
    // Whoever ends a session by hand knows that it is over.
    final isSurprise = hasReachedTarget || _focus.lastEndedBySleep;
    if (!isSurprise || isShowingResult()) {
      _deliverNews();
      return;
    }

    final news = _takeNews();
    _notifier.sessionFinished(
      title: () => hasReachedTarget
          ? FocusStrings.finishedTitle(session.type)
          : FocusStrings.stoppedTitle(session.type),
      body: () => UiStrings.sentences([
        hasReachedTarget
            ? FocusStrings.finishedBody(
                session.actualFocusTime,
                session.distractionsTracked
                    ? session.productivityScore.round()
                    : null,
              )
            : FocusStrings.endedBySleep(session.endTime!),
        ?news?.call(),
      ]),
    );
  }
}

/// "15 phút ở Google Chrome", with a question from [prompt].
AppNotice reminderNotice(MindfulPrompt prompt, String appName, Duration time) {
  final text = UiStrings.reminder(prompt);
  return AppNotice(
    kind: 'reminder',
    title: UiStrings.timeInApp(appName, time),
    body: text.message,
    suggestions: text.suggestions,
    duration: prompt.displayDuration,
    // The next reminder about the same app takes the place of this one.
    replaces: 'reminder:$appName',
  );
}

/// What [notice] looks like in the corner of the window.
Notice noticeInWindow(AppNotice notice) => Notice(
  kind: switch (notice.kind) {
    'cue' => NoticeKind.cue,
    'achievement' || 'session' => NoticeKind.achievement,
    _ => NoticeKind.reminder,
  },
  title: notice.title,
  message: notice.body,
  suggestions: notice.suggestions,
  duration: notice.duration ?? Duration(seconds: notice.kind == 'cue' ? 3 : 4),
  replaces: notice.replaces,
);
