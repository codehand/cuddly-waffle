import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_clock.dart';
import 'macos_app_tracker.dart';
import 'health_score_service.dart';
import 'awareness_service.dart';
import 'mindfulness_service.dart';

/// Service to handle daily reset logic efficiently
/// Automatically resets once per day at midnight or when user first interacts with the app
class DailyResetService {
  static DailyResetService? _instance;
  static DailyResetService get instance => _instance ??= DailyResetService._();
  DailyResetService._();

  static const String _lastResetDateKey = 'last_reset_date';
  static const String _lastInteractionDateKey = 'last_interaction_date';

  /// Drops the cached singleton (cancelling its timer) so each test can
  /// start from a clean state.
  @visibleForTesting
  static void resetInstanceForTesting() {
    _instance?.dispose();
    _instance = null;
  }

  final MacOSAppTracker _tracker = MacOSAppTracker.instance;
  final HealthScoreService _healthScoreService = HealthScoreService.instance;
  final AwarenessService _awareness = AwarenessService.instance;
  final MindfulnessService _mindfulness = MindfulnessService.instance;

  bool _isInitialized = false;
  DateTime? _lastResetDate;
  Timer? _dailyResetTimer;

  /// Runs before a reset removes old records, whoever started it: the shell,
  /// a refresh, or the timer here. The shell uses it to save the exact times
  /// of past days. If it fails, nothing is removed, and the reset is tried
  /// again at the next check.
  Future<void> Function()? beforeReset;

  /// Initialize the service and start automatic daily reset timer
  Future<void> initialize() async {
    if (_isInitialized) return;

    final prefs = await SharedPreferences.getInstance();

    // Load last reset date
    final lastResetString = prefs.getString(_lastResetDateKey);
    if (lastResetString != null) {
      _lastResetDate = DateTime.parse(lastResetString);
    }


    _isInitialized = true;
    print('📅 Daily Reset Service initialized');
    print('📅 Last reset: $_lastResetDate');

    // Start automatic daily reset timer
    _startAutomaticDailyResetTimer();
  }

  /// Start timer to automatically check for daily reset every 30 minutes
  void _startAutomaticDailyResetTimer() {
    _dailyResetTimer?.cancel(); // Cancel existing timer if any

    // Check every 30 minutes for daily reset (more frequent to catch day changes)
    _dailyResetTimer = Timer.periodic(const Duration(minutes: 30), (timer) async {
      try {
        print('⏰ Automatic daily reset check triggered (30min interval)');
        await checkAndResetIfNeeded();
      } catch (e) {
        print('❌ Error in automatic daily reset check: $e');
      }
    });

    print('⏰ Automatic daily reset timer started (checks every 30 minutes)');
  }

  /// Stop the automatic daily reset timer
  void stopAutomaticTimer() {
    _dailyResetTimer?.cancel();
    _dailyResetTimer = null;
    print('⏰ Automatic daily reset timer stopped');
  }

  /// Check if we need to reset for a new day. Calls at the same time share
  /// one check.
  Future<bool> checkAndResetIfNeeded() =>
      _runningCheck ??= _check().whenComplete(() => _runningCheck = null);
  Future<bool>? _runningCheck;

  Future<bool> _check() async {
    await initialize();
    
    final now = AppClock.now();
    final today = DateTime(now.year, now.month, now.day);
    
    // Update last interaction date
    await _updateLastInteractionDate(now);
    
    // Check if we need to reset
    final needsReset = _shouldResetForNewDay(today);
    
    if (needsReset) {
      print('🗓️ New day detected! Performing daily reset...');
      await _performDailyReset(today);
      await _updateLastResetDate(today);
      return true;
    }
    
    return false;
  }

  /// Check if we should reset for a new day
  bool _shouldResetForNewDay(DateTime today) {
    // If we've never reset before, we should reset
    if (_lastResetDate == null) {
      print('📅 First time running - needs reset');
      return true;
    }
    
    // If the last reset was on a different day, we should reset
    final lastResetDay = DateTime(
      _lastResetDate!.year, 
      _lastResetDate!.month, 
      _lastResetDate!.day
    );
    
    final needsReset = !today.isAtSameMomentAs(lastResetDay);
    
    if (needsReset) {
      print('📅 Last reset: $lastResetDay, Today: $today - needs reset');
    } else {
      print('📅 Already reset today - skipping');
    }
    
    return needsReset;
  }

  /// Perform the actual daily reset.
  ///
  /// Stored records already carry their own date, so a new day only resets
  /// in-memory counters and flushes the running session; it never deletes
  /// stored usage, health scores or focus streaks.
  Future<void> _performDailyReset(DateTime today) async {
    try {
      print('🔄 Starting daily reset (in-memory only)...');
      await beforeReset?.call();

      // 1. Reset health score service for new day
      print('💚 Resetting health score service...');
      await _healthScoreService.resetForNewDay();

      // 2. Reset awareness service in-memory state
      print('🏆 Resetting awareness service...');
      await _awareness.resetForNewDay();

      // 3. Reset mindfulness service (clears daily usage tracking)
      print('🧘 Resetting mindfulness service...');
      await _mindfulness.resetForNewDay();

      // 4. Flush the running session and apply the retention limit
      print('🔄 Starting fresh tracking...');
      await _tracker.refreshTodayData();

      print('✅ Daily reset completed, stored records untouched');

    } catch (e) {
      print('❌ Error during daily reset: $e');
      rethrow;
    }
  }

  /// Update last reset date in storage
  Future<void> _updateLastResetDate(DateTime date) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastResetDateKey, date.toIso8601String());
    _lastResetDate = date;
    print('📅 Updated last reset date: $date');
  }

  /// Update last interaction date in storage
  Future<void> _updateLastInteractionDate(DateTime date) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastInteractionDateKey, date.toIso8601String());
  }

  /// Get last reset date
  DateTime? get lastResetDate => _lastResetDate;
  
  @visibleForTesting
  bool get isWatching => _dailyResetTimer?.isActive ?? false;

  /// Dispose the service and clean up timers
  void dispose() {
    stopAutomaticTimer();
    print('📅 Daily Reset Service disposed');
  }
}
