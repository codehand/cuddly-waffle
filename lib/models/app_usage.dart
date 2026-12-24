class AppUsage {
  final String appName;
  final String executablePath;
  final DateTime startTime;
  final DateTime endTime;
  final Duration duration;
  final DateTime date;

  AppUsage({
    required this.appName,
    required this.executablePath,
    required this.startTime,
    required this.endTime,
    required this.duration,
    required this.date,
  });

  // Convert to JSON for storage
  Map<String, dynamic> toJson() {
    return {
      'appName': appName,
      'executablePath': executablePath,
      'startTime': startTime.millisecondsSinceEpoch,
      'endTime': endTime.millisecondsSinceEpoch,
      'duration': duration.inMilliseconds,
      'date': date.millisecondsSinceEpoch,
    };
  }

  // Create from JSON
  factory AppUsage.fromJson(Map<String, dynamic> json) {
    return AppUsage(
      appName: json['appName'],
      executablePath: json['executablePath'],
      startTime: DateTime.fromMillisecondsSinceEpoch(json['startTime']),
      endTime: DateTime.fromMillisecondsSinceEpoch(json['endTime']),
      duration: Duration(milliseconds: json['duration']),
      date: DateTime.fromMillisecondsSinceEpoch(json['date']),
    );
  }

  @override
  String toString() {
    return 'AppUsage(appName: $appName, duration: ${duration.inMinutes} minutes)';
  }
}

class DailyAppUsage {
  final String appName;
  final DateTime date;
  final Duration totalDuration;
  final int sessionCount;
  final int launchCount; // Add launchCount property

  DailyAppUsage({
    required this.appName,
    required this.date,
    required this.totalDuration,
    required this.sessionCount,
    this.launchCount = 1, // Default to 1 launch
  });

  Map<String, dynamic> toJson() {
    return {
      'appName': appName,
      'date': date.millisecondsSinceEpoch,
      'totalDuration': totalDuration.inMilliseconds,
      'sessionCount': sessionCount,
      'launchCount': launchCount,
    };
  }

  factory DailyAppUsage.fromJson(Map<String, dynamic> json) {
    return DailyAppUsage(
      appName: json['appName'],
      date: DateTime.fromMillisecondsSinceEpoch(json['date']),
      totalDuration: Duration(milliseconds: json['totalDuration']),
      sessionCount: json['sessionCount'],
      launchCount: json['launchCount'] ?? 1,
    );
  }

  /// Create a copy with modified values
  DailyAppUsage copyWith({
    String? appName,
    DateTime? date,
    Duration? totalDuration,
    int? sessionCount,
    int? launchCount,
  }) {
    return DailyAppUsage(
      appName: appName ?? this.appName,
      date: date ?? this.date,
      totalDuration: totalDuration ?? this.totalDuration,
      sessionCount: sessionCount ?? this.sessionCount,
      launchCount: launchCount ?? this.launchCount,
    );
  }

  @override
  String toString() {
    return 'DailyAppUsage(appName: $appName, duration: ${totalDuration.inMinutes} minutes, sessions: $sessionCount)';
  }
}
