import '../services/app_clock.dart';

/// Focus session types
enum FocusType {
  work,        // Work/productivity focus
  study,       // Learning/study focus
  creative,    // Creative work focus
  general,     // General focus session
  pomodoro,    // Pomodoro technique session
  deepWork,    // Deep work session (2+ hours)
  meeting,     // Meeting/collaboration focus
  activeBreak, // Active break session
}

/// Focus session states
enum FocusSessionState {
  planned,     // Session planned but not started
  active,      // Currently running
  paused,      // Temporarily paused
  completed,   // Successfully completed
  cancelled,   // Cancelled before completion
  interrupted, // Interrupted by distractions
}

/// Pomodoro phases
enum PomodoroPhase {
  focus,       // 25-minute focus period
  shortBreak,  // 5-minute break
  longBreak,   // 15-30 minute break
}

/// One visit to a distracting app during a focus session, at its real time.
class FocusDistraction {
  const FocusDistraction({
    required this.appName,
    required this.start,
    required this.end,
  });

  final String appName;
  final DateTime start;
  final DateTime end;

  Duration get duration => end.difference(start);

  Map<String, dynamic> toJson() => {
    'app': appName,
    'start': start.millisecondsSinceEpoch,
    'end': end.millisecondsSinceEpoch,
  };

  factory FocusDistraction.fromJson(Map<String, dynamic> json) =>
      FocusDistraction(
        appName: json['app'] ?? '',
        start: DateTime.fromMillisecondsSinceEpoch(json['start'] ?? 0),
        end: DateTime.fromMillisecondsSinceEpoch(
          json['end'] ?? json['start'] ?? 0,
        ),
      );

  @override
  bool operator ==(Object other) =>
      other is FocusDistraction &&
      other.appName == appName &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode => Object.hash(appName, start, end);

  @override
  String toString() => 'FocusDistraction($appName, $start, $end)';
}

/// A stretch of a running session in which no time was counted: a pause by
/// the user, or a gap in which the machine slept. Held in memory for the
/// running screen only; it is not stored.
class FocusBreak {
  const FocusBreak({
    required this.start,
    required this.end,
    this.machineSlept = false,
  });

  final DateTime start;
  final DateTime end;

  /// True when the break was a sleep gap rather than a chosen pause.
  final bool machineSlept;

  Duration get duration => end.difference(start);
}

/// Focus session model
class FocusSession {
  final String id;
  final FocusType type;
  final FocusSessionState state;
  final DateTime startTime;
  final DateTime? endTime;
  final DateTime? pausedAt;
  final Duration? targetDuration;
  final List<String> allowedApps;
  final List<String> blockedApps;
  final int distractionCount;

  /// Time spent in apps that count as distractions during this session.
  final Duration distractedTime;

  /// The visits to distracting apps at their real times, for the strip of
  /// the running session. Sessions stored before this field exists load
  /// with an empty list.
  final List<FocusDistraction> distractions;

  /// Whether distractions were actually tracked during this session. False
  /// for sessions stored before tracking existed and for sessions run
  /// without chosen app lists; their scores mean nothing and are not shown.
  final bool distractionsTracked;

  final Duration actualFocusTime;
  final Duration pausedDuration;
  final double productivityScore;
  final String? goal;
  final List<String> achievements;
  final PomodoroPhase? pomodoroPhase;
  final int pomodoroRound;

  FocusSession({
    required this.id,
    required this.type,
    this.state = FocusSessionState.planned,
    required this.startTime,
    this.endTime,
    this.pausedAt,
    this.targetDuration,
    this.allowedApps = const [],
    this.blockedApps = const [],
    this.distractionCount = 0,
    this.distractedTime = Duration.zero,
    this.distractions = const [],
    this.distractionsTracked = false,
    this.actualFocusTime = Duration.zero,
    this.pausedDuration = Duration.zero,
    this.productivityScore = 0.0,
    this.goal,
    this.achievements = const [],
    this.pomodoroPhase,
    this.pomodoroRound = 0,
  });

  /// Get session duration
  Duration get duration {
    if (endTime != null) {
      return endTime!.difference(startTime);
    }
    return AppClock.now().difference(startTime);
  }

  /// Check if session is completed
  bool get isCompleted => state == FocusSessionState.completed;

  /// Check if session is active
  bool get isActive => state == FocusSessionState.active;

  /// Check if session is paused
  bool get isPaused => state == FocusSessionState.paused;

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'state': state.name,
      'startTime': startTime.millisecondsSinceEpoch,
      'endTime': endTime?.millisecondsSinceEpoch,
      'pausedAt': pausedAt?.millisecondsSinceEpoch,
      'targetDuration': targetDuration?.inMinutes,
      'allowedApps': allowedApps,
      'blockedApps': blockedApps,
      'distractionCount': distractionCount,
      'distractedTimeSeconds': distractedTime.inSeconds,
      'distractions': [for (final visit in distractions) visit.toJson()],
      'distractionsTracked': distractionsTracked,
      // Seconds, so short sessions and partial minutes are not lost.
      // Records written before this change hold whole minutes under the
      // old keys; fromJson still reads those.
      'actualFocusTimeSeconds': actualFocusTime.inSeconds,
      'pausedDurationSeconds': pausedDuration.inSeconds,
      'productivityScore': productivityScore,
      'goal': goal,
      'achievements': achievements,
      'pomodoroPhase': pomodoroPhase?.name,
      'pomodoroRound': pomodoroRound,
    };
  }

  /// Create from JSON
  factory FocusSession.fromJson(Map<String, dynamic> json) {
    return FocusSession(
      id: json['id'],
      type: FocusType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => FocusType.general,
      ),
      state: FocusSessionState.values.firstWhere(
        (e) => e.name == json['state'],
        orElse: () => FocusSessionState.planned,
      ),
      startTime: DateTime.fromMillisecondsSinceEpoch(json['startTime']),
      endTime: json['endTime'] != null
          ? DateTime.fromMillisecondsSinceEpoch(json['endTime'])
          : null,
      pausedAt: json['pausedAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch(json['pausedAt'])
          : null,
      targetDuration: json['targetDuration'] != null
          ? Duration(minutes: json['targetDuration'])
          : null,
      allowedApps: List<String>.from(json['allowedApps'] ?? []),
      blockedApps: List<String>.from(json['blockedApps'] ?? []),
      distractionCount: json['distractionCount'] ?? 0,
      distractedTime: Duration(seconds: json['distractedTimeSeconds'] ?? 0),
      // Sessions from before this field exists hold no visit times.
      distractions: [
        for (final visit in json['distractions'] ?? const [])
          FocusDistraction.fromJson(Map<String, dynamic>.from(visit)),
      ],
      // Sessions stored before distraction tracking existed never tracked
      // distractions, so their stored scores stay hidden.
      distractionsTracked: json['distractionsTracked'] ?? false,
      actualFocusTime: json['actualFocusTimeSeconds'] != null
          ? Duration(seconds: json['actualFocusTimeSeconds'])
          : Duration(minutes: json['actualFocusTime'] ?? 0),
      pausedDuration: json['pausedDurationSeconds'] != null
          ? Duration(seconds: json['pausedDurationSeconds'])
          : Duration(minutes: json['pausedDuration'] ?? 0),
      productivityScore: json['productivityScore']?.toDouble() ?? 0.0,
      goal: json['goal'],
      achievements: List<String>.from(json['achievements'] ?? []),
      pomodoroPhase: json['pomodoroPhase'] != null
          ? PomodoroPhase.values.firstWhere(
              (e) => e.name == json['pomodoroPhase'],
              orElse: () => PomodoroPhase.focus,
            )
          : null,
      pomodoroRound: json['pomodoroRound'] ?? 0,
    );
  }

  /// Copy with new values. Leaving a pause needs [isResumed]: a null
  /// [pausedAt] means "as before".
  FocusSession copyWith({
    String? id,
    FocusType? type,
    FocusSessionState? state,
    DateTime? startTime,
    DateTime? endTime,
    DateTime? pausedAt,
    Duration? targetDuration,
    List<String>? allowedApps,
    List<String>? blockedApps,
    int? distractionCount,
    Duration? distractedTime,
    List<FocusDistraction>? distractions,
    bool? distractionsTracked,
    Duration? actualFocusTime,
    Duration? pausedDuration,
    double? productivityScore,
    String? goal,
    List<String>? achievements,
    PomodoroPhase? pomodoroPhase,
    int? pomodoroRound,
    bool isResumed = false,
  }) {
    return FocusSession(
      id: id ?? this.id,
      type: type ?? this.type,
      state: state ?? this.state,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      pausedAt: isResumed ? null : pausedAt ?? this.pausedAt,
      targetDuration: targetDuration ?? this.targetDuration,
      allowedApps: allowedApps ?? this.allowedApps,
      blockedApps: blockedApps ?? this.blockedApps,
      distractionCount: distractionCount ?? this.distractionCount,
      distractedTime: distractedTime ?? this.distractedTime,
      distractions: distractions ?? this.distractions,
      distractionsTracked: distractionsTracked ?? this.distractionsTracked,
      actualFocusTime: actualFocusTime ?? this.actualFocusTime,
      pausedDuration: pausedDuration ?? this.pausedDuration,
      productivityScore: productivityScore ?? this.productivityScore,
      goal: goal ?? this.goal,
      achievements: achievements ?? this.achievements,
      pomodoroPhase: pomodoroPhase ?? this.pomodoroPhase,
      pomodoroRound: pomodoroRound ?? this.pomodoroRound,
    );
  }

  @override
  String toString() {
    return 'FocusSession(type: $type, duration: ${duration.inMinutes}min, active: $isActive)';
  }
}

/// Focus streak tracking model
class FocusStreak {
  final DateTime date;
  final int currentStreak;
  final int longestStreak;
  final Duration totalFocusTime;
  final int sessionsCompleted;
  final double averageProductivity;
  final List<String> achievements;

  FocusStreak({
    required this.date,
    required this.currentStreak,
    required this.longestStreak,
    required this.totalFocusTime,
    required this.sessionsCompleted,
    required this.averageProductivity,
    this.achievements = const [],
  });

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'date': date.millisecondsSinceEpoch,
      'currentStreak': currentStreak,
      'longestStreak': longestStreak,
      // Seconds; records written before this change hold whole minutes
      // under 'totalFocusTime' and fromJson still reads those.
      'totalFocusTimeSeconds': totalFocusTime.inSeconds,
      'sessionsCompleted': sessionsCompleted,
      'averageProductivity': averageProductivity,
      'achievements': achievements,
    };
  }

  /// Create from JSON
  factory FocusStreak.fromJson(Map<String, dynamic> json) {
    return FocusStreak(
      date: DateTime.fromMillisecondsSinceEpoch(json['date']),
      currentStreak: json['currentStreak'],
      longestStreak: json['longestStreak'],
      totalFocusTime: json['totalFocusTimeSeconds'] != null
          ? Duration(seconds: json['totalFocusTimeSeconds'])
          : Duration(minutes: json['totalFocusTime'] ?? 0),
      sessionsCompleted: json['sessionsCompleted'],
      averageProductivity: json['averageProductivity']?.toDouble() ?? 0.0,
      achievements: List<String>.from(json['achievements'] ?? []),
    );
  }

  /// Copy with new values
  FocusStreak copyWith({
    DateTime? date,
    int? currentStreak,
    int? longestStreak,
    Duration? totalFocusTime,
    int? sessionsCompleted,
    double? averageProductivity,
    List<String>? achievements,
  }) {
    return FocusStreak(
      date: date ?? this.date,
      currentStreak: currentStreak ?? this.currentStreak,
      longestStreak: longestStreak ?? this.longestStreak,
      totalFocusTime: totalFocusTime ?? this.totalFocusTime,
      sessionsCompleted: sessionsCompleted ?? this.sessionsCompleted,
      averageProductivity: averageProductivity ?? this.averageProductivity,
      achievements: achievements ?? this.achievements,
    );
  }

  @override
  String toString() {
    return 'FocusStreak(current: $currentStreak, longest: $longestStreak, sessions: $sessionsCompleted)';
  }
}

/// Usage pattern detection model
class UsagePattern {
  final String appName;
  final DateTime detectedAt;
  final PatternType type;
  final Duration duration;
  final int frequency;
  final double confidence;
  final String description;

  UsagePattern({
    required this.appName,
    required this.detectedAt,
    required this.type,
    required this.duration,
    required this.frequency,
    required this.confidence,
    required this.description,
  });

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'appName': appName,
      'detectedAt': detectedAt.millisecondsSinceEpoch,
      'type': type.name,
      // Seconds, so patterns shorter than a minute are not stored as 0.
      // Records written before this change hold whole minutes under
      // 'duration' and fromJson still reads those.
      'durationSeconds': duration.inSeconds,
      'frequency': frequency,
      'confidence': confidence,
      'description': description,
    };
  }

  /// Create from JSON
  factory UsagePattern.fromJson(Map<String, dynamic> json) {
    return UsagePattern(
      appName: json['appName'],
      detectedAt: DateTime.fromMillisecondsSinceEpoch(json['detectedAt']),
      type: PatternType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => PatternType.normal,
      ),
      duration: json['durationSeconds'] != null
          ? Duration(seconds: json['durationSeconds'])
          : Duration(minutes: json['duration'] ?? 0),
      frequency: json['frequency'],
      confidence: json['confidence']?.toDouble() ?? 0.0,
      description: json['description'],
    );
  }

  @override
  String toString() {
    return 'UsagePattern(app: $appName, type: $type, confidence: ${(confidence * 100).round()}%)';
  }
}

/// Types of usage patterns
enum PatternType {
  mindlessScrolling,  // Rapid, repetitive interactions
  deepFocus,         // Long, uninterrupted usage
  taskSwitching,     // Frequent app switching
  procrastination,   // Avoiding productive apps
  normal,            // Regular usage pattern
}

/// Context awareness data
class ContextData {
  final DateTime timestamp;
  final String currentApp;
  final Duration sessionDuration;
  final int appSwitchCount;
  final bool isWorkHours;
  final bool isWeekend;
  final double batteryLevel;
  final String location; // work, home, other
  final List<String> recentApps;

  ContextData({
    required this.timestamp,
    required this.currentApp,
    required this.sessionDuration,
    required this.appSwitchCount,
    required this.isWorkHours,
    required this.isWeekend,
    this.batteryLevel = 1.0,
    this.location = 'unknown',
    this.recentApps = const [],
  });

  /// Check if user is in deep focus: at least one uninterrupted pomodoro
  /// length in the same app, with almost no recent app switches.
  /// [appSwitchCount] counts switches in a sliding window, so this becomes
  /// true again once switching stops.
  bool get isInDeepFocus {
    return sessionDuration >= const Duration(minutes: 25) &&
           appSwitchCount <= 2;
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'timestamp': timestamp.millisecondsSinceEpoch,
      'currentApp': currentApp,
      'sessionDuration': sessionDuration.inMinutes,
      'appSwitchCount': appSwitchCount,
      'isWorkHours': isWorkHours,
      'isWeekend': isWeekend,
      'batteryLevel': batteryLevel,
      'location': location,
      'recentApps': recentApps,
    };
  }

  /// Create from JSON
  factory ContextData.fromJson(Map<String, dynamic> json) {
    return ContextData(
      timestamp: DateTime.fromMillisecondsSinceEpoch(json['timestamp']),
      currentApp: json['currentApp'],
      sessionDuration: Duration(minutes: json['sessionDuration']),
      appSwitchCount: json['appSwitchCount'],
      isWorkHours: json['isWorkHours'],
      isWeekend: json['isWeekend'],
      batteryLevel: json['batteryLevel']?.toDouble() ?? 1.0,
      location: json['location'] ?? 'unknown',
      recentApps: List<String>.from(json['recentApps'] ?? []),
    );
  }

  @override
  String toString() {
    return 'ContextData(app: $currentApp, duration: ${sessionDuration.inMinutes}min, switches: $appSwitchCount)';
  }
}
