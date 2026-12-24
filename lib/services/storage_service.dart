import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_usage.dart';
import '../models/app_limit.dart';

class StorageService {
  static const String _usageKey = 'app_usage_data';
  static const String _limitsKey = 'app_limits_data';
  static const String _healthScoresKey = 'health_scores_data';

  static StorageService? _instance;
  static StorageService get instance => _instance ??= StorageService._();
  StorageService._();

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  // App Usage Storage
  Future<void> saveAppUsage(List<AppUsage> usageList) async {
    await init();
    final jsonList = usageList.map((usage) => usage.toJson()).toList();
    await _prefs!.setString(_usageKey, jsonEncode(jsonList));
  }

  /// The stored records, with every one whose storing has begun. A session
  /// that has just ended is never missing.
  Future<List<AppUsage>> getAppUsage() async {
    while (_lastUsageWrite != null) {
      await _lastUsageWrite;
    }
    return _readAppUsage();
  }

  Future<List<AppUsage>> _readAppUsage() async {
    await init();
    final jsonString = _prefs!.getString(_usageKey);
    if (jsonString == null) return [];

    final jsonList = jsonDecode(jsonString) as List;
    return jsonList.map((json) => AppUsage.fromJson(json)).toList();
  }

  /// Null while nothing is being written.
  Future<void>? _lastUsageWrite;

  /// Applies [change] to the stored usage records as one serialised
  /// read-modify-write. Every change to the stored list must go through
  /// here: two overlapping cycles (a new record and the retention pass, or
  /// the two segments of a session split at midnight) would drop records.
  Future<void> updateAppUsage(
      List<AppUsage> Function(List<AppUsage> current) change) {
    final previous = _lastUsageWrite;
    final write = () async {
      if (previous != null) await previous;
      await saveAppUsage(change(await _readAppUsage()));
    }();
    late final Future<void> done;
    done = write.then((_) {}, onError: (_) {}).whenComplete(() {
      if (identical(_lastUsageWrite, done)) _lastUsageWrite = null;
    });
    _lastUsageWrite = done;
    return write;
  }

  Future<void> addAppUsage(AppUsage usage) {
    // Refuse a record that is clearly invalid instead of cleaning up whole
    // days later: an end before its start cannot be real usage.
    if (usage.endTime.isBefore(usage.startTime)) {
      print('Refusing invalid usage record for ${usage.appName}: '
          'ends ${usage.endTime} before it starts ${usage.startTime}');
      return Future<void>.value();
    }
    return updateAppUsage((current) => current..add(usage));
  }

  // App Limits Storage
  Future<void> saveAppLimits(List<AppLimit> limits) async {
    await init();
    final jsonList = limits.map((limit) => limit.toJson()).toList();
    await _prefs!.setString(_limitsKey, jsonEncode(jsonList));
  }

  Future<List<AppLimit>> getAppLimits() async {
    await init();
    final jsonString = _prefs!.getString(_limitsKey);
    if (jsonString == null) return [];
    
    final jsonList = jsonDecode(jsonString) as List;
    return jsonList.map((json) => AppLimit.fromJson(json)).toList();
  }

  Future<void> addOrUpdateAppLimit(AppLimit limit) async {
    final currentLimits = await getAppLimits();
    final existingIndex = currentLimits.indexWhere(
      (l) => l.appName == limit.appName,
    );
    
    if (existingIndex != -1) {
      currentLimits[existingIndex] = limit;
    } else {
      currentLimits.add(limit);
    }
    
    await saveAppLimits(currentLimits);
  }

  // Health Scores Storage
  Future<void> saveHealthScores(List<Map<String, dynamic>> healthScores) async {
    await init();
    await _prefs!.setString(_healthScoresKey, jsonEncode(healthScores));
  }

  Future<List<Map<String, dynamic>>> getHealthScores() async {
    await init();
    final jsonString = _prefs!.getString(_healthScoresKey);
    if (jsonString == null) return [];

    final jsonList = jsonDecode(jsonString) as List;
    return jsonList.cast<Map<String, dynamic>>();
  }

  // Generic data storage methods
  Future<void> saveData(String key, dynamic data) async {
    await init();
    await _prefs!.setString(key, jsonEncode(data));
  }

  Future<dynamic> getData(String key) async {
    await init();
    final jsonString = _prefs!.getString(key);
    if (jsonString == null) return null;
    return jsonDecode(jsonString);
  }

  Future<void> removeData(String key) async {
    await init();
    await _prefs!.remove(key);
  }

  /// Every stored key, for removing whole families of keys at once.
  Future<Set<String>> getKeys() async {
    await init();
    return _prefs!.getKeys();
  }
}
