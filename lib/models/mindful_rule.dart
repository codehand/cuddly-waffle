import 'package:flutter/material.dart';
import '../services/app_clock.dart';

/// Intervention levels for mindful usage system
enum InterventionLevel {
  subtle,     // Small visual cue
  gentle,     // Soft notification
  mindful,    // Pause prompt
  reflective, // Deep reflection question
}

/// Schedule types for mindful rules
enum ScheduleType {
  always,     // Always active
  workHours,  // 9AM-5PM weekdays
  personal,   // Outside work hours
  custom,     // Custom time range
}

/// Mindful rule for gentle usage guidance
class MindfulRule {
  final String id;
  final String name;
  final String description;
  final List<String> targetApps;
  final ScheduleType scheduleType;
  final TimeOfDay? startTime;
  final TimeOfDay? endTime;
  final List<int>? weekdays; // 1=Monday, 7=Sunday
  final InterventionLevel maxLevel;
  final Duration warningThreshold;
  final Duration reflectionThreshold;
  final bool isEnabled;
  final DateTime createdAt;
  final DateTime? lastTriggered;

  MindfulRule({
    required this.id,
    required this.name,
    required this.description,
    required this.targetApps,
    required this.scheduleType,
    this.startTime,
    this.endTime,
    this.weekdays,
    required this.maxLevel,
    required this.warningThreshold,
    required this.reflectionThreshold,
    this.isEnabled = true,
    required this.createdAt,
    this.lastTriggered,
  });

  /// Convert to JSON for storage
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'targetApps': targetApps,
      'scheduleType': scheduleType.name,
      'startTime': startTime != null ? '${startTime!.hour}:${startTime!.minute}' : null,
      'endTime': endTime != null ? '${endTime!.hour}:${endTime!.minute}' : null,
      'weekdays': weekdays,
      'maxLevel': maxLevel.name,
      'warningThreshold': warningThreshold.inMinutes,
      'reflectionThreshold': reflectionThreshold.inMinutes,
      'isEnabled': isEnabled,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'lastTriggered': lastTriggered?.millisecondsSinceEpoch,
    };
  }

  /// Create from JSON
  factory MindfulRule.fromJson(Map<String, dynamic> json) {
    return MindfulRule(
      id: json['id'],
      name: json['name'],
      description: json['description'],
      targetApps: List<String>.from(json['targetApps']),
      scheduleType: ScheduleType.values.firstWhere(
        (e) => e.name == json['scheduleType'],
        orElse: () => ScheduleType.always,
      ),
      startTime: json['startTime'] != null 
          ? _parseTimeOfDay(json['startTime'])
          : null,
      endTime: json['endTime'] != null 
          ? _parseTimeOfDay(json['endTime'])
          : null,
      weekdays: json['weekdays'] != null 
          ? List<int>.from(json['weekdays'])
          : null,
      maxLevel: InterventionLevel.values.firstWhere(
        (e) => e.name == json['maxLevel'],
        orElse: () => InterventionLevel.gentle,
      ),
      warningThreshold: Duration(minutes: json['warningThreshold']),
      reflectionThreshold: Duration(minutes: json['reflectionThreshold']),
      isEnabled: json['isEnabled'] ?? true,
      createdAt: DateTime.fromMillisecondsSinceEpoch(json['createdAt']),
      lastTriggered: json['lastTriggered'] != null
          ? DateTime.fromMillisecondsSinceEpoch(json['lastTriggered'])
          : null,
    );
  }

  /// Parse time string to TimeOfDay
  static TimeOfDay _parseTimeOfDay(String timeString) {
    final parts = timeString.split(':');
    return TimeOfDay(
      hour: int.parse(parts[0]),
      minute: int.parse(parts[1]),
    );
  }

  /// Check if rule is active at given time
  bool isActiveAt(DateTime dateTime) {
    if (!isEnabled) return false;

    switch (scheduleType) {
      case ScheduleType.always:
        return true;
      
      case ScheduleType.workHours:
        final weekday = dateTime.weekday;
        if (weekday > 5) return false; // Weekend
        final time = TimeOfDay.fromDateTime(dateTime);
        final workStart = const TimeOfDay(hour: 9, minute: 0);
        final workEnd = const TimeOfDay(hour: 17, minute: 0);
        return _isTimeInRange(time, workStart, workEnd);
      
      case ScheduleType.personal:
        final weekday = dateTime.weekday;
        if (weekday <= 5) {
          // Weekday - outside work hours
          final time = TimeOfDay.fromDateTime(dateTime);
          final workStart = const TimeOfDay(hour: 9, minute: 0);
          final workEnd = const TimeOfDay(hour: 17, minute: 0);
          return !_isTimeInRange(time, workStart, workEnd);
        }
        return true; // Weekend
      
      case ScheduleType.custom:
        if (weekdays != null && !weekdays!.contains(dateTime.weekday)) {
          return false;
        }
        if (startTime != null && endTime != null) {
          final time = TimeOfDay.fromDateTime(dateTime);
          return _isTimeInRange(time, startTime!, endTime!);
        }
        return true;
    }
  }

  /// Whether this rule targets [appName].
  ///
  /// Target names match without regard to case and by whole words, so a
  /// rule listing "Chrome" fires for "Google Chrome", while a short target
  /// never matches part of a longer word ("Chrome" does not match
  /// "Chromium"). Rules saved by older versions match without being edited.
  bool matchesApp(String appName) {
    final appWords = _words(appName);
    return targetApps.any((target) => _containsPhrase(appWords, _words(target)));
  }

  /// Runs of letters and digits; everything else separates words.
  static final RegExp _wordRuns = RegExp(r'[\p{L}\p{N}]+', unicode: true);

  static List<String> _words(String text) => _wordRuns
      .allMatches(text.toLowerCase())
      .map((match) => match.group(0)!)
      .toList();

  /// Whether [wanted] appears in [words] as a contiguous run of whole words.
  static bool _containsPhrase(List<String> words, List<String> wanted) {
    if (wanted.isEmpty) return false;
    for (var start = 0; start + wanted.length <= words.length; start++) {
      var matches = true;
      for (var i = 0; i < wanted.length; i++) {
        if (words[start + i] != wanted[i]) {
          matches = false;
          break;
        }
      }
      if (matches) return true;
    }
    return false;
  }

  /// Check if time is in range
  bool _isTimeInRange(TimeOfDay time, TimeOfDay start, TimeOfDay end) {
    final timeMinutes = time.hour * 60 + time.minute;
    final startMinutes = start.hour * 60 + start.minute;
    final endMinutes = end.hour * 60 + end.minute;
    
    if (startMinutes <= endMinutes) {
      return timeMinutes >= startMinutes && timeMinutes <= endMinutes;
    } else {
      // Crosses midnight
      return timeMinutes >= startMinutes || timeMinutes <= endMinutes;
    }
  }

  /// Copy with new values
  MindfulRule copyWith({
    String? id,
    String? name,
    String? description,
    List<String>? targetApps,
    ScheduleType? scheduleType,
    TimeOfDay? startTime,
    TimeOfDay? endTime,
    List<int>? weekdays,
    InterventionLevel? maxLevel,
    Duration? warningThreshold,
    Duration? reflectionThreshold,
    bool? isEnabled,
    DateTime? createdAt,
    DateTime? lastTriggered,
  }) {
    return MindfulRule(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      targetApps: targetApps ?? this.targetApps,
      scheduleType: scheduleType ?? this.scheduleType,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      weekdays: weekdays ?? this.weekdays,
      maxLevel: maxLevel ?? this.maxLevel,
      warningThreshold: warningThreshold ?? this.warningThreshold,
      reflectionThreshold: reflectionThreshold ?? this.reflectionThreshold,
      isEnabled: isEnabled ?? this.isEnabled,
      createdAt: createdAt ?? this.createdAt,
      lastTriggered: lastTriggered ?? this.lastTriggered,
    );
  }

  @override
  String toString() {
    return 'MindfulRule(name: $name, apps: $targetApps, enabled: $isEnabled)';
  }
}

/// The user's own reminder choice for one app, made in the rules table.
///
/// MindfulnessService follows it instead of every [MindfulRule] for exactly
/// that app, matched by its full name, so changing one app never changes
/// another. Apps without an entry keep following the rules.
class ReminderOverride {
  const ReminderOverride({this.after, this.workHoursOnly = false});

  /// Remind this long after the app comes to the front; null reminds never.
  final Duration? after;

  /// Remind only from 9:00 to 17:00, Monday to Friday.
  final bool workHoursOnly;

  Map<String, dynamic> toJson() => {
        'afterMinutes': after?.inMinutes ?? 0,
        'workHoursOnly': workHoursOnly,
      };

  factory ReminderOverride.fromJson(Map<String, dynamic> json) {
    final minutes = json['afterMinutes'];
    return ReminderOverride(
      after: minutes is int && minutes > 0 ? Duration(minutes: minutes) : null,
      workHoursOnly: json['workHoursOnly'] == true,
    );
  }

  /// The rule this choice stands for, or null when it reminds never.
  ///
  /// The service reminds at every full [after] of uninterrupted use, with
  /// the stronger wording from the second reminder on.
  MindfulRule? asRule(String appName) {
    final after = this.after;
    if (after == null) return null;
    return MindfulRule(
      id: 'app_override:$appName',
      name: appName,
      description: '',
      targetApps: [appName],
      scheduleType:
          workHoursOnly ? ScheduleType.workHours : ScheduleType.always,
      maxLevel: InterventionLevel.reflective,
      warningThreshold: after,
      reflectionThreshold: after * 2,
      createdAt: DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ReminderOverride &&
      other.after == after &&
      other.workHoursOnly == workHoursOnly;

  @override
  int get hashCode => Object.hash(after, workHoursOnly);

  @override
  String toString() =>
      'ReminderOverride(after: $after, workHoursOnly: $workHoursOnly)';
}

/// Predefined mindful rule templates
class MindfulRuleTemplates {
  static MindfulRule workFocus() {
    return MindfulRule(
      id: 'work_focus',
      name: 'Work Focus',
      description: 'Gentle reminders during work hours to stay focused',
      targetApps: ['Chrome', 'Safari', 'YouTube', 'Instagram', 'Twitter'],
      scheduleType: ScheduleType.workHours,
      maxLevel: InterventionLevel.mindful,
      warningThreshold: const Duration(minutes: 15),
      reflectionThreshold: const Duration(minutes: 30),
      createdAt: AppClock.now(),
    );
  }

  static MindfulRule socialMediaBalance() {
    return MindfulRule(
      id: 'social_balance',
      name: 'Social Media Balance',
      description: 'Mindful usage of social media apps',
      targetApps: ['Instagram', 'TikTok', 'Twitter', 'Facebook'],
      scheduleType: ScheduleType.always,
      maxLevel: InterventionLevel.reflective,
      warningThreshold: const Duration(minutes: 20),
      reflectionThreshold: const Duration(minutes: 45),
      createdAt: AppClock.now(),
    );
  }
}
