class AppLimit {
  final String appName;
  final Duration dailyLimit;
  final bool isEnabled;
  final DateTime createdAt;
  final DateTime? lastModified;

  AppLimit({
    required this.appName,
    required this.dailyLimit,
    required this.isEnabled,
    required this.createdAt,
    this.lastModified,
  });

  Map<String, dynamic> toJson() {
    return {
      'appName': appName,
      'dailyLimit': dailyLimit.inMilliseconds,
      'isEnabled': isEnabled,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'lastModified': lastModified?.millisecondsSinceEpoch,
    };
  }

  factory AppLimit.fromJson(Map<String, dynamic> json) {
    return AppLimit(
      appName: json['appName'],
      dailyLimit: Duration(milliseconds: json['dailyLimit']),
      isEnabled: json['isEnabled'],
      createdAt: DateTime.fromMillisecondsSinceEpoch(json['createdAt']),
      lastModified: json['lastModified'] != null
          ? DateTime.fromMillisecondsSinceEpoch(json['lastModified'])
          : null,
    );
  }

  AppLimit copyWith({
    String? appName,
    Duration? dailyLimit,
    bool? isEnabled,
    DateTime? createdAt,
    DateTime? lastModified,
  }) {
    return AppLimit(
      appName: appName ?? this.appName,
      dailyLimit: dailyLimit ?? this.dailyLimit,
      isEnabled: isEnabled ?? this.isEnabled,
      createdAt: createdAt ?? this.createdAt,
      lastModified: lastModified ?? this.lastModified,
    );
  }

  @override
  String toString() {
    return 'AppLimit(appName: $appName, limit: $dailyLimit, enabled: $isEnabled)';
  }
}
