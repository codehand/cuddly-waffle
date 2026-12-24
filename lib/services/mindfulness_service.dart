import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../models/mindful_rule.dart';
import '../models/mindful_prompt.dart';
import 'app_clock.dart';
import 'storage_service.dart';
import 'macos_app_tracker.dart';

/// Service for managing mindful usage interventions
class MindfulnessService {
  static MindfulnessService? _instance;
  static MindfulnessService get instance => _instance ??= MindfulnessService._();
  MindfulnessService._()
      : _now = AppClock.now,
        _foregroundApp = _trackerForegroundApp;

  /// Lets tests stand in for the clock and the foreground-app lookup, so
  /// behaviour is checkable without timers or macOS permissions.
  @visibleForTesting
  MindfulnessService.forTesting({
    DateTime Function()? now,
    String? Function()? foregroundApp,
  })  : _now = now ?? AppClock.now,
        _foregroundApp = foregroundApp ?? _trackerForegroundApp;

  static String? _trackerForegroundApp() => MacOSAppTracker.instance.currentApp;

  final DateTime Function() _now;
  final String? Function() _foregroundApp;

  final StorageService _storage = StorageService.instance;

  /// How long an app may stay out of the foreground before its session
  /// ends. A shorter switch away (a quick glance at another app) keeps the
  /// session running; after a longer absence returning starts a new session.
  static const Duration shortSwitchGrace = Duration(seconds: 30);

  /// The least time between two shown reminders, per rule and app. A short
  /// chosen time cannot flood the screen: a due reminder waits until this
  /// much time has passed since the one before.
  static const Duration reminderCooldown = Duration(minutes: 5);

  /// The longest gap between two checks that still counts as continuous
  /// monitoring. Checks run every 30 seconds, so a gap this long means the
  /// machine slept or monitoring stalled and nothing saw the foreground app
  /// meanwhile: every session starts over. A merely late timer stays well
  /// under this. Cooldowns are real time and survive the gap.
  static const Duration maxCheckGap = Duration(minutes: 2);

  // Current state
  DateTime? _lastCheckTime;
  final Map<String, DateTime> _appStartTimes = {};
  /// When a check first saw each app out of the foreground; removed when
  /// the app returns or its session is dropped.
  final Map<String, DateTime> _appLeftForegroundAt = {};
  /// When the last reminder was shown, per rule and app.
  final Map<String, DateTime> _lastShownReminders = {};
  Timer? _monitoringTimer;
  bool _isMonitoring = false;
  
  // Callbacks for UI updates
  /// A reminder is due: which one, for which app, and how long that app has
  /// been in front.
  void Function(MindfulPrompt prompt, String appName, Duration time)?
      onPromptTriggered;

  /// The same for rules that only want a small sign.
  void Function(String appName, Duration time)? onVisualCueTriggered;

  // Storage keys
  static const String _rulesKey = 'mindful_rules';
  static const String _promptHistoryKey = 'prompt_history';
  static const String _reminderOverridesKey = 'reminder_overrides';

  /// Start mindful monitoring
  Future<void> startMonitoring() async {
    if (_isMonitoring) return;
    
    _isMonitoring = true;
    
    // Monitor every 30 seconds
    _monitoringTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      _checkMindfulInterventions();
    });
    
    print('Mindfulness monitoring started');
  }

  /// Stop mindful monitoring
  void stopMonitoring() {
    _isMonitoring = false;
    _monitoringTimer?.cancel();
    _monitoringTimer = null;
    print('Mindfulness monitoring stopped');
  }

  /// Runs one intervention check, as the monitoring timer would.
  @visibleForTesting
  Future<void> checkOnce() => _checkMindfulInterventions();

  /// Check for mindful interventions
  Future<void> _checkMindfulInterventions() async {
    final now = _now();
    final currentApp = _foregroundApp();
    _updateSessions(currentApp, now);

    if (currentApp == null) {
      print('🧘 Mindfulness: No current app detected');
      return;
    }

    final rules = await getMindfulRules();
    print('🧘 Mindfulness: Checking $currentApp with ${rules.length} rules');

    // Calculate current session duration
    final sessionStart = _appStartTimes[currentApp]!;
    final sessionDuration = now.difference(sessionStart);

    // The user's own choice from the rules table replaces every rule for
    // exactly this app; other apps keep following the rules.
    final override = (await getReminderOverrides())[currentApp];
    if (override != null) {
      final rule = override.asRule(currentApp);
      if (rule != null && rule.isActiveAt(now)) {
        await _evaluateRule(rule, currentApp, sessionDuration, now);
      }
      return;
    }

    // Check each rule
    for (final rule in rules) {
      if (!rule.isActiveAt(now)) continue;
      if (!rule.matchesApp(currentApp)) continue;

      await _evaluateRule(rule, currentApp, sessionDuration, now);
    }
  }

  /// Updates session start times for the app in the foreground at [now].
  ///
  /// An app that left the foreground is marked the first time a check sees
  /// it gone; once it has been away longer than [shortSwitchGrace] its start
  /// time is cleared, so returning starts a new session. Within the grace a
  /// brief switch away does not restart the session.
  void _updateSessions(String? currentApp, DateTime now) {
    final lastCheck = _lastCheckTime;
    _lastCheckTime = now;
    if (lastCheck != null && now.difference(lastCheck) > maxCheckGap) {
      // Sleep or a stall, not app usage: no session may span the gap.
      _appStartTimes.clear();
      _appLeftForegroundAt.clear();
    }

    for (final app in _appStartTimes.keys.toList()) {
      if (app == currentApp) continue;
      final leftAt = _appLeftForegroundAt.putIfAbsent(app, () => now);
      if (now.difference(leftAt) > shortSwitchGrace) {
        _appStartTimes.remove(app);
        _appLeftForegroundAt.remove(app);
      }
    }
    // Marks without a session are stale (for example after a daily reset).
    _appLeftForegroundAt.removeWhere(
        (app, _) => app != currentApp && !_appStartTimes.containsKey(app));

    if (currentApp == null) return;

    final leftAt = _appLeftForegroundAt.remove(currentApp);
    final awayTooLong =
        leftAt != null && now.difference(leftAt) > shortSwitchGrace;
    if (awayTooLong || !_appStartTimes.containsKey(currentApp)) {
      _appStartTimes[currentApp] = now;
    }
  }

  /// Evaluate a specific rule.
  ///
  /// A reminder is due at every full [MindfulRule.warningThreshold] of
  /// uninterrupted use: nothing before the chosen time, the first reminder
  /// when it is reached, another at each further multiple. From twice the
  /// chosen time on, the stronger wording is used, within the rule's
  /// [MindfulRule.maxLevel]. Two reminders for the same rule and app are
  /// never closer than [reminderCooldown].
  Future<void> _evaluateRule(
    MindfulRule rule,
    String appName,
    Duration sessionDuration,
    DateTime now,
  ) async {
    final threshold = rule.warningThreshold;
    if (threshold <= Duration.zero) return;
    if (sessionDuration < threshold) return;

    // How many full thresholds have passed, and when the last one was
    // reached: one reminder per threshold.
    final passed =
        sessionDuration.inMicroseconds ~/ threshold.inMicroseconds;
    final reachedAt = now.subtract(sessionDuration - threshold * passed);
    final last = _lastShownReminders[_reminderKey(rule.id, appName)];
    if (last != null) {
      if (!last.isBefore(reachedAt)) return;
      if (now.difference(last) < reminderCooldown) return;
    }

    final wanted = passed >= 2
        ? InterventionLevel.reflective
        : InterventionLevel.mindful;
    final level =
        InterventionLevel.values[min(wanted.index, rule.maxLevel.index)];

    final shown =
        await _showReminder(rule, appName, level, sessionDuration);
    if (!shown) return;

    _lastShownReminders[_reminderKey(rule.id, appName)] = now;
    // lastTriggered marks reminders actually shown, not mere evaluations.
    await _updateRule(rule.copyWith(lastTriggered: now));
  }

  static String _reminderKey(String ruleId, String appName) =>
      '$ruleId\n$appName';

  /// Shows the reminder for [level]; true when something was presented.
  Future<bool> _showReminder(
    MindfulRule rule,
    String appName,
    InterventionLevel level,
    Duration time,
  ) async {
    if (level == InterventionLevel.subtle) {
      // Visual cue only - small indicator
      onVisualCueTriggered?.call(appName, time);
      await _logIntervention(rule.id, InterventionLevel.subtle, appName);
      return true;
    }

    final prompts = MindfulPromptTemplates.getPromptsByLevel(level);
    final prompt = _selectRandomPrompt(prompts);
    if (prompt == null) return false;

    onPromptTriggered?.call(prompt, appName, time);
    await _logIntervention(rule.id, level, appName);
    return true;
  }

  /// Select random prompt from list
  MindfulPrompt? _selectRandomPrompt(List<MindfulPrompt> prompts) {
    if (prompts.isEmpty) return null;
    final random = Random();
    return prompts[random.nextInt(prompts.length)];
  }

  /// Log intervention for analytics
  Future<void> _logIntervention(
    String ruleId, 
    InterventionLevel level, 
    String appName
  ) async {
    final history = await _getPromptHistory();
    history.add({
      'ruleId': ruleId,
      'level': level.name,
      'appName': appName,
      'timestamp': _now().millisecondsSinceEpoch,
    });
    
    // Keep only last 100 interventions
    if (history.length > 100) {
      history.removeRange(0, history.length - 100);
    }
    
    await _storage.saveData(_promptHistoryKey, history);
  }

  /// Get prompt history
  Future<List<Map<String, dynamic>>> _getPromptHistory() async {
    final data = await _storage.getData(_promptHistoryKey);
    if (data == null) return [];
    return List<Map<String, dynamic>>.from(data);
  }

  /// Save mindful rules
  Future<void> saveMindfulRules(List<MindfulRule> rules) async {
    final jsonList = rules.map((rule) => rule.toJson()).toList();
    await _storage.saveData(_rulesKey, jsonList);
  }

  /// Get mindful rules
  Future<List<MindfulRule>> getMindfulRules() async {
    final data = await _storage.getData(_rulesKey);
    if (data == null) return _getDefaultRules();
    
    final jsonList = List<Map<String, dynamic>>.from(data);
    return jsonList.map((json) => MindfulRule.fromJson(json)).toList();
  }

  /// Get default rules
  List<MindfulRule> _getDefaultRules() {
    return [
      MindfulRuleTemplates.workFocus(),
      MindfulRuleTemplates.socialMediaBalance(),
    ];
  }

  /// The user's reminder choices per app, keyed by the full app name.
  Future<Map<String, ReminderOverride>> getReminderOverrides() async {
    final data = await _storage.getData(_reminderOverridesKey);
    if (data is! Map) return {};
    final overrides = <String, ReminderOverride>{};
    for (final entry in data.entries) {
      final value = entry.value;
      if (value is Map) {
        overrides[entry.key.toString()] =
            ReminderOverride.fromJson(Map<String, dynamic>.from(value));
      }
    }
    return overrides;
  }

  /// Sets the reminder for exactly [appName]; no other app changes.
  Future<void> setReminderOverride(
    String appName,
    ReminderOverride override,
  ) async {
    final overrides = await getReminderOverrides();
    overrides[appName] = override;
    await _saveReminderOverrides(overrides);
  }

  Future<void> _saveReminderOverrides(
    Map<String, ReminderOverride> overrides,
  ) async {
    await _storage.saveData(
      _reminderOverridesKey,
      overrides.map((app, override) => MapEntry(app, override.toJson())),
    );
  }

  /// Update existing rule
  Future<void> _updateRule(MindfulRule updatedRule) async {
    final rules = await getMindfulRules();
    final index = rules.indexWhere((rule) => rule.id == updatedRule.id);
    
    if (index != -1) {
      rules[index] = updatedRule;
      await saveMindfulRules(rules);
    }
  }

  /// Check if monitoring is active
  bool get isMonitoring => _isMonitoring;

  /// Starts every app session over on a new day.
  Future<void> resetForNewDay() async {
    _appStartTimes.clear();
    _appLeftForegroundAt.clear();
  }
}
