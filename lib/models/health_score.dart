/// Health score data model for tracking daily wellness metrics
class HealthScore {
  final DateTime date;
  final int score; // 0-100
  final String mood; // happy, content, neutral, concerned, sad
  final List<String> factors; // What affected the score
  final Duration totalScreenTime;
  final Duration productiveTime;
  final Duration distractingTime;
  final int appSwitches;

  /// Adherence to app limits, 0.0-1.0. Null when no limit applied that day;
  /// the value is then left out of storage and out of the score.
  final double? adherenceToLimits;

  /// All time in the records of the finished day, set when [productiveTime]
  /// and [distractingTime] were taken from them. Records that add up to less
  /// are no longer complete.
  ///
  /// Null until then, and always in versions before December 2026. Those knew
  /// few work apps, so without this value little or no productive time may
  /// only mean that the apps were not recognised.
  final Duration? recordedTime;

  HealthScore({
    required this.date,
    required this.score,
    required this.mood,
    required this.factors,
    required this.totalScreenTime,
    required this.productiveTime,
    required this.distractingTime,
    required this.appSwitches,
    this.adherenceToLimits,
    this.recordedTime,
  });

  /// Convert to JSON for storage
  Map<String, dynamic> toJson() {
    return {
      'date': date.millisecondsSinceEpoch,
      'score': score,
      'mood': mood,
      'factors': factors,
      'totalScreenTime': totalScreenTime.inMilliseconds,
      'productiveTime': productiveTime.inMilliseconds,
      'distractingTime': distractingTime.inMilliseconds,
      'appSwitches': appSwitches,
      if (adherenceToLimits != null) 'adherenceToLimits': adherenceToLimits,
      if (recordedTime != null) 'recordedTime': recordedTime!.inMilliseconds,
    };
  }

  /// Create from JSON
  factory HealthScore.fromJson(Map<String, dynamic> json) {
    return HealthScore(
      date: DateTime.fromMillisecondsSinceEpoch(json['date']),
      score: json['score'],
      mood: json['mood'],
      factors: List<String>.from(json['factors']),
      totalScreenTime: Duration(milliseconds: json['totalScreenTime']),
      productiveTime: Duration(milliseconds: json['productiveTime']),
      distractingTime: Duration(milliseconds: json['distractingTime']),
      appSwitches: json['appSwitches'],
      // Older records always stored a value (0.75 when no limit applied);
      // they keep loading as stored. Newer records may leave it out.
      adherenceToLimits: (json['adherenceToLimits'] as num?)?.toDouble(),
      recordedTime: json['recordedTime'] is num
          ? Duration(milliseconds: (json['recordedTime'] as num).round())
          : null,
    );
  }

  /// Copy with new values
  HealthScore copyWith({
    DateTime? date,
    int? score,
    String? mood,
    List<String>? factors,
    Duration? totalScreenTime,
    Duration? productiveTime,
    Duration? distractingTime,
    int? appSwitches,
    double? adherenceToLimits,
    Duration? recordedTime,
  }) {
    return HealthScore(
      date: date ?? this.date,
      score: score ?? this.score,
      mood: mood ?? this.mood,
      factors: factors ?? this.factors,
      totalScreenTime: totalScreenTime ?? this.totalScreenTime,
      productiveTime: productiveTime ?? this.productiveTime,
      distractingTime: distractingTime ?? this.distractingTime,
      appSwitches: appSwitches ?? this.appSwitches,
      adherenceToLimits: adherenceToLimits ?? this.adherenceToLimits,
      recordedTime: recordedTime ?? this.recordedTime,
    );
  }

  @override
  String toString() {
    return 'HealthScore(date: $date, score: $score, mood: $mood)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is HealthScore &&
        other.date.day == date.day &&
        other.date.month == date.month &&
        other.date.year == date.year;
  }

  @override
  int get hashCode {
    return date.day.hashCode ^ date.month.hashCode ^ date.year.hashCode;
  }
}
