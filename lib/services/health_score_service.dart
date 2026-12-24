import 'dart:math' as math;
import '../models/health_score.dart';
import '../models/app_usage.dart';
import '../models/app_limit.dart';
import 'app_classification_service.dart';
import 'app_clock.dart';
import 'storage_service.dart';
import 'calendar_service.dart';

/// Service for calculating and managing health scores
class HealthScoreService {
  static HealthScoreService? _instance;
  static HealthScoreService get instance => _instance ??= HealthScoreService._();
  HealthScoreService._();

  final StorageService _storage = StorageService.instance;
  final CalendarService _calendar = CalendarService.instance;

  // Health score calculation weights. When a component has no value (no
  // applicable app limit, or too little active time to judge the switch
  // rate), its weight is shared among the others by dividing through the
  // total weight of the present components.
  static const double _screenTimeWeight = 0.40; // 40%
  static const double _productivityWeight = 0.30; // 30%
  static const double _appSwitchingWeight = 0.15; // 15%
  static const double _limitsAdherenceWeight = 0.15; // 15%

  // App-switch rate thresholds, in real app switches per active hour. A
  // switch is one change from one app to another in the day's usage records.
  // 30 per hour -- a switch every two minutes, sustained across the active
  // time -- marks fragmented use and triggers the warning; up to 6 per hour
  // reads as focused work on long tasks.
  static const double _focusedSwitchesPerHour = 6;
  static const double _moderateSwitchesPerHour = 12;
  static const double _busySwitchesPerHour = 20;
  static const double _frequentSwitchesPerHour = 30; // warning threshold
  static const double _franticSwitchesPerHour = 45;

  // With less active time than this the switch rate is too noisy to judge:
  // the switching component is left out of the score and no warning is shown.
  static const Duration _minActiveTimeForSwitchRate = Duration(hours: 1);

  // Default productive apps whose names are ordinary words. They match only
  // when they are the entire app name, so "Tower Defense", "Night Rider" and
  // "Code Vein" stay unmatched. ("Code - Insiders" is listed separately.)
  // The user's own choice in AppClassificationService wins over these lists.
  static const List<String> _productiveAppsExactName = [
    // Editors and IDEs
    'Code', // macOS reports VS Code as "Code"
    'Cursor',
    'Zed',
    'Nova',
    'Rider',
    'Fleet',
    // Terminals
    'Terminal',
    'Warp',
    // API clients
    'Postman',
    'Insomnia',
    // Developer tools
    'Tower',
    'Fork',
    'Docker',
    // AI coding tools
    'Orca',
    'Claude',
    // Office and writing
    'Finder',
    'Notes',
    'Calendar',
    'Mail',
    'Pages',
    'Numbers',
    'Keynote',
    'Notion',
    'Obsidian',
  ];

  // Default productive apps with distinctive names. Entries match the app
  // name exactly or as whole words, never as substrings, so "IntelliJ IDEA"
  // also matches "IntelliJ IDEA CE".
  static const List<String> _productiveAppsWholeWord = [
    // Editors and IDEs
    'Xcode',
    'Visual Studio Code',
    'Code - Insiders',
    'Sublime Text',
    'Android Studio',
    'IntelliJ IDEA',
    'PyCharm',
    'WebStorm',
    'PhpStorm',
    'RubyMine',
    'CLion',
    'GoLand',
    'DataGrip',
    // Terminals
    'iTerm',
    'iTerm2',
    'Alacritty',
    'Ghostty',
    // Database clients
    'TablePlus',
    'Sequel Ace',
    'Sequel Pro',
    'DBeaver',
    'pgAdmin',
    'MongoDB Compass',
    'Beekeeper Studio',
    'Azure Data Studio',
    'NoSQLBooster', // macOS reports it as "NoSQLBooster for MongoDB"
    // Developer tools
    'GitHub Desktop',
    'Sourcetree',
    'Docker Desktop',
    'OrbStack',
    // Office and writing
    'Microsoft Word',
    'Microsoft Excel',
    'Microsoft PowerPoint',
    'Microsoft Outlook',
  ];

  // Distracting app categories
  static const List<String> _distractingApps = [
    'Safari',
    'Chrome',
    'Firefox',
    'YouTube',
    'Netflix',
    'Spotify',
    'Discord',
    'Slack',
    'WhatsApp',
    'Telegram',
    'Instagram',
    'Twitter',
    'Facebook',
    'TikTok',
    'Reddit',
  ];

  /// Calculate health score for a specific date
  Future<HealthScore> calculateHealthScore(
    DateTime date,
    List<DailyAppUsage> dailyUsage,
  ) async {
    // Get app limits for adherence calculation
    final appLimits = await _storage.getAppLimits();

    // The user's own classifications, read fresh on every calculation so a
    // change in settings applies the next time a score is calculated.
    final overrides = await AppClassificationService.instance.getOverrides();

    final totalScreenTime = dailyUsage.fold<Duration>(
      Duration.zero,
      (sum, app) => sum + app.totalDuration,
    );

    final appSwitches = await _countAppSwitches(date, dailyUsage);
    final switchesPerActiveHour =
        _switchesPerActiveHour(appSwitches, totalScreenTime);

    // Calculate individual components. A null component (no applicable app
    // limit; too little active time to judge the switch rate) is left out of
    // the score and its weight is shared among the other components.
    final screenTimeScore = _calculateScreenTimeScore(dailyUsage);
    final productivityScore = _calculateProductivityScore(dailyUsage, overrides);
    final appSwitchingScore = _calculateAppSwitchingScore(switchesPerActiveHour);
    final adherenceScore = _calculateLimitsAdherenceScore(dailyUsage, appLimits);

    // Calculate weighted final score
    var weightedSum = screenTimeScore * _screenTimeWeight +
        productivityScore * _productivityWeight;
    var totalWeight = _screenTimeWeight + _productivityWeight;
    if (appSwitchingScore != null) {
      weightedSum += appSwitchingScore * _appSwitchingWeight;
      totalWeight += _appSwitchingWeight;
    }
    if (adherenceScore != null) {
      weightedSum += adherenceScore * _limitsAdherenceWeight;
      totalWeight += _limitsAdherenceWeight;
    }
    final finalScore = (weightedSum / totalWeight).round().clamp(0, 100);

    // Determine mood based on score
    final mood = _getMoodFromScore(finalScore);

    // Generate factors that affected the score
    final factors = _generateScoreFactors(
      finalScore,
      screenTimeScore,
      productivityScore,
      switchesPerActiveHour,
      adherenceScore,
      dailyUsage,
    );

    final productiveTime = _calculateProductiveTime(dailyUsage, overrides);
    final distractingTime = _calculateDistractingTime(dailyUsage, overrides);

    return HealthScore(
      date: date,
      score: finalScore,
      mood: mood,
      factors: factors,
      totalScreenTime: totalScreenTime,
      productiveTime: productiveTime,
      distractingTime: distractingTime,
      appSwitches: appSwitches,
      adherenceToLimits:
          adherenceScore == null ? null : adherenceScore / 100,
    );
  }

  /// Counts real app switches for [date]: the number of changes from one app
  /// to another across the day's usage records in time order.
  ///
  /// Consecutive records of the same app are not switches; sessions may be
  /// split at midnight, after sleep or on refresh. When no per-session
  /// records exist for the day (older data may have been pruned), falls back
  /// to an estimate from the aggregated session counts: S sessions mean at
  /// most S - 1 switches.
  Future<int> _countAppSwitches(
    DateTime date,
    List<DailyAppUsage> dailyUsage,
  ) async {
    final allUsage = await _storage.getAppUsage();
    final dayRecords = allUsage
        .where((usage) => _isSameDay(usage.date, date))
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    if (dayRecords.isEmpty) {
      final totalSessions = dailyUsage.fold<int>(
        0,
        (sum, app) => sum + app.sessionCount,
      );
      return math.max(0, totalSessions - 1);
    }

    var switches = 0;
    for (var i = 1; i < dayRecords.length; i++) {
      if (dayRecords[i].appName != dayRecords[i - 1].appName) switches++;
    }
    return switches;
  }

  /// Switches per active hour, or null with less than
  /// [_minActiveTimeForSwitchRate] of active time, where the rate is too
  /// noisy to judge.
  double? _switchesPerActiveHour(int appSwitches, Duration activeTime) {
    if (activeTime < _minActiveTimeForSwitchRate) return null;
    return appSwitches / (activeTime.inMinutes / 60.0);
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  /// Calculate screen time score (0-100)
  /// Less screen time = higher score
  double _calculateScreenTimeScore(List<DailyAppUsage> dailyUsage) {
    final totalMinutes = dailyUsage.fold<int>(
      0,
      (sum, app) => sum + app.totalDuration.inMinutes,
    );
    
    // Ideal screen time: 2 hours (120 minutes)
    // Acceptable: up to 4 hours (240 minutes)
    // Poor: 6+ hours (360+ minutes)
    
    if (totalMinutes <= 120) return 100; // Excellent
    if (totalMinutes <= 180) return 90;  // Very good
    if (totalMinutes <= 240) return 80;  // Good
    if (totalMinutes <= 300) return 70;  // Fair
    if (totalMinutes <= 360) return 60;  // Acceptable
    if (totalMinutes <= 480) return 40;  // Poor
    if (totalMinutes <= 600) return 20;  // Very poor
    return 10; // Critical
  }

  /// Calculate productivity score (0-100)
  /// More productive apps usage = higher score
  double _calculateProductivityScore(
    List<DailyAppUsage> dailyUsage,
    Map<String, AppClassification> overrides,
  ) {
    final totalMinutes = dailyUsage.fold<int>(
      0,
      (sum, app) => sum + app.totalDuration.inMinutes,
    );

    if (totalMinutes == 0) return 50; // Neutral if no usage

    final productiveMinutes = dailyUsage
        .where((app) => _isProductiveApp(app.appName, overrides))
        .fold<int>(0, (sum, app) => sum + app.totalDuration.inMinutes);

    final distractingMinutes = dailyUsage
        .where((app) => _isDistractingApp(app.appName, overrides))
        .fold<int>(0, (sum, app) => sum + app.totalDuration.inMinutes);
    
    // Calculate productivity ratio
    final productivityRatio = productiveMinutes / totalMinutes;
    final distractionRatio = distractingMinutes / totalMinutes;
    
    // Score based on productivity vs distraction ratio
    final baseScore = (productivityRatio * 100).clamp(0, 100);
    final distractionPenalty = (distractionRatio * 50).clamp(0, 50);
    
    return (baseScore - distractionPenalty + 50).clamp(0, 100).toDouble();
  }

  /// Calculate app switching score (0-100) from the switch rate.
  /// Less frequent switching = higher score.
  ///
  /// Returns null with less than [_minActiveTimeForSwitchRate] of active
  /// time (no rate to judge); the component is then left out of the score.
  double? _calculateAppSwitchingScore(double? switchesPerActiveHour) {
    if (switchesPerActiveHour == null) return null;
    if (switchesPerActiveHour <= _focusedSwitchesPerHour) return 100;
    if (switchesPerActiveHour <= _moderateSwitchesPerHour) return 90;
    if (switchesPerActiveHour <= _busySwitchesPerHour) return 75;
    if (switchesPerActiveHour < _frequentSwitchesPerHour) return 55;
    if (switchesPerActiveHour < _franticSwitchesPerHour) return 40;
    return 20;
  }

  /// Calculate limits adherence score (0-100)
  /// Better adherence to set limits = higher score
  ///
  /// Returns null when no limit applies that day (none set, none enabled, or
  /// no limited app used); the component is then left out of the score.
  double? _calculateLimitsAdherenceScore(
    List<DailyAppUsage> dailyUsage,
    List<AppLimit> appLimits,
  ) {
    if (appLimits.isEmpty) return null;

    double totalAdherence = 0;
    int applicableLimits = 0;

    for (final limit in appLimits) {
      if (!limit.isEnabled) continue;

      final usage = dailyUsage
          .where((app) => app.appName == limit.appName)
          .fold<Duration>(Duration.zero, (sum, app) => sum + app.totalDuration);

      if (usage.inMinutes > 0) {
        applicableLimits++;
        final adherenceRatio = math.min(1.0, limit.dailyLimit.inMinutes / usage.inMinutes);
        totalAdherence += adherenceRatio;
      }
    }

    if (applicableLimits == 0) return null;

    final averageAdherence = totalAdherence / applicableLimits;
    return (averageAdherence * 100).clamp(0, 100);
  }

  /// Get mood string from score
  String _getMoodFromScore(int score) {
    if (score >= 80) return 'happy';
    if (score >= 60) return 'content';
    if (score >= 40) return 'neutral';
    if (score >= 20) return 'concerned';
    return 'sad';
  }

  /// Generate factors that affected the score
  List<String> _generateScoreFactors(
    int finalScore,
    double screenTimeScore,
    double productivityScore,
    double? switchesPerActiveHour,
    double? adherenceScore,
    List<DailyAppUsage> dailyUsage,
  ) {
    final factors = <String>[];

    // Screen time factors
    if (screenTimeScore <= 40) {
      factors.add('High screen time');
    } else if (screenTimeScore >= 90) {
      factors.add('Excellent screen time management');
    }

    // Productivity factors
    if (productivityScore >= 80) {
      factors.add('High productivity app usage');
    } else if (productivityScore <= 40) {
      factors.add('Low productivity app usage');
    }

    // App switching factors: judged by switches per active hour, and only
    // with at least _minActiveTimeForSwitchRate of active time.
    if (switchesPerActiveHour != null) {
      if (switchesPerActiveHour >= _frequentSwitchesPerHour) {
        factors.add('Frequent app switching');
      } else if (switchesPerActiveHour <= _focusedSwitchesPerHour) {
        factors.add('Good focus on fewer apps');
      }
    }

    // Adherence factors, only when a limit applied that day
    if (adherenceScore != null) {
      if (adherenceScore <= 40) {
        factors.add('Poor adherence to app limits');
      } else if (adherenceScore >= 90) {
        factors.add('Excellent adherence to limits');
      }
    }
    
    // Overall factors
    if (finalScore >= 90) {
      factors.add('Outstanding digital wellness!');
    } else if (finalScore <= 30) {
      factors.add('Digital wellness needs attention');
    }
    
    return factors.isEmpty ? ['Normal usage patterns'] : factors;
  }

  /// The classification the built-in default lists give [appName].
  ///
  /// The user's own choice (AppClassificationService) wins over this; use
  /// [classifyApp] for the effective classification.
  static AppClassification defaultClassification(String appName) {
    if (_productiveAppsExactName
            .any((pattern) => _nameEquals(appName, pattern)) ||
        _productiveAppsWholeWord
            .any((pattern) => _nameMatches(appName, pattern))) {
      return AppClassification.productive;
    }
    if (_distractingApps.any((pattern) => _nameMatches(appName, pattern))) {
      return AppClassification.distracting;
    }
    return AppClassification.neutral;
  }

  /// The effective classification of [appName]: the user's choice in
  /// [overrides] when present, otherwise the built-in default lists.
  static AppClassification classifyApp(
    String appName,
    Map<String, AppClassification> overrides,
  ) {
    return overrides[appName] ?? defaultClassification(appName);
  }

  /// Whether [pattern] is the entire [appName], case-insensitive.
  static bool _nameEquals(String appName, String pattern) {
    return appName.toLowerCase().trim() == pattern.toLowerCase().trim();
  }

  /// Whether [pattern] matches [appName] exactly or as whole words.
  ///
  /// Comparison is case-insensitive. A match must be bounded by the start or
  /// end of the name or by a non-alphanumeric character, so "IntelliJ IDEA"
  /// matches "IntelliJ IDEA CE" but "pgAdmin" does not match "pgAdmins".
  static bool _nameMatches(String appName, String pattern) {
    if (_nameEquals(appName, pattern)) return true;
    final name = appName.toLowerCase().trim();
    final target = pattern.toLowerCase().trim();
    final wholeWords =
        RegExp('(^|[^a-z0-9])${RegExp.escape(target)}([^a-z0-9]|\$)');
    return wholeWords.hasMatch(name);
  }

  /// Check if app is considered productive
  bool _isProductiveApp(
    String appName,
    Map<String, AppClassification> overrides,
  ) {
    return classifyApp(appName, overrides) == AppClassification.productive;
  }

  /// Check if app is considered distracting
  bool _isDistractingApp(
    String appName,
    Map<String, AppClassification> overrides,
  ) {
    return classifyApp(appName, overrides) == AppClassification.distracting;
  }

  /// Calculate productive time from daily usage
  Duration _calculateProductiveTime(
    List<DailyAppUsage> dailyUsage,
    Map<String, AppClassification> overrides,
  ) {
    return dailyUsage
        .where((app) => _isProductiveApp(app.appName, overrides))
        .fold<Duration>(Duration.zero, (sum, app) => sum + app.totalDuration);
  }

  /// Calculate distracting time from daily usage
  Duration _calculateDistractingTime(
    List<DailyAppUsage> dailyUsage,
    Map<String, AppClassification> overrides,
  ) {
    return dailyUsage
        .where((app) => _isDistractingApp(app.appName, overrides))
        .fold<Duration>(Duration.zero, (sum, app) => sum + app.totalDuration);
  }

  /// Calculate and save health score for today
  Future<HealthScore?> calculateAndSaveTodayScore(List<DailyAppUsage> todayUsage) async {
    // Don't create health score if there's no usage data
    // This means the app wasn't actively tracking anything
    if (todayUsage.isEmpty) {
      return null;
    }

    final today = AppClock.now();
    final healthScore = await calculateHealthScore(today, todayUsage);
    await _calendar.addOrUpdateHealthScore(healthScore);
    return healthScore;
  }

  /// Reset health score service for new day.
  ///
  /// Scores are stored per date, so a new day needs no deletion: the new
  /// day simply has no score until usage is recorded. This must never
  /// remove stored scores (see issue #5).
  Future<void> resetForNewDay() async {
    final today = AppClock.now();
    print('💚 Health Score Service: Ready for ${today.day}/${today.month}/${today.year}, stored scores untouched');
  }
}
