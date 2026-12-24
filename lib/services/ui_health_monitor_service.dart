import 'dart:async';
import 'package:flutter/material.dart';
import 'app_clock.dart';

/// Service to monitor and maintain UI health to prevent blur/degradation
class UIHealthMonitorService {
  static UIHealthMonitorService? _instance;
  static UIHealthMonitorService get instance => _instance ??= UIHealthMonitorService._();
  UIHealthMonitorService._();

  Timer? _healthCheckTimer;
  bool _isMonitoring = false;
  DateTime _lastRefresh = AppClock.now();
  int _refreshCount = 0;
  
  // Callbacks for UI refresh
  VoidCallback? onUIRefreshNeeded;
  VoidCallback? onAggressiveRefreshNeeded;

  /// Start monitoring UI health
  void startMonitoring() {
    if (_isMonitoring) return;
    
    _isMonitoring = true;
    _lastRefresh = AppClock.now();
    _refreshCount = 0;
    
    // Check UI health every 2 minutes
    _healthCheckTimer = Timer.periodic(const Duration(minutes: 2), (timer) {
      _checkUIHealth();
    });
    
    print('🔍 UI Health Monitor started');
  }

  /// Stop monitoring
  void stopMonitoring() {
    _healthCheckTimer?.cancel();
    _healthCheckTimer = null;
    _isMonitoring = false;
    print('🔍 UI Health Monitor stopped');
  }

  /// Check UI health and trigger refresh if needed
  void _checkUIHealth() {
    final now = AppClock.now();
    final timeSinceLastRefresh = now.difference(_lastRefresh);
    
    print('🔍 UI Health Check: ${timeSinceLastRefresh.inMinutes} minutes since last refresh');
    
    // If more than 4 minutes since last refresh, trigger refresh
    if (timeSinceLastRefresh.inMinutes >= 4) {
      print('⚠️ UI may be degrading - triggering refresh');
      _triggerUIRefresh();
    }
    
    // If more than 8 minutes, trigger aggressive refresh
    if (timeSinceLastRefresh.inMinutes >= 8) {
      print('🚨 UI degradation detected - triggering aggressive refresh');
      _triggerAggressiveRefresh();
    }
  }

  /// Trigger normal UI refresh
  void _triggerUIRefresh() {
    _refreshCount++;
    _lastRefresh = AppClock.now();
    
    print('🔄 UI Health Monitor: Triggering refresh #$_refreshCount');
    onUIRefreshNeeded?.call();
  }

  /// Trigger aggressive UI refresh
  void _triggerAggressiveRefresh() {
    _refreshCount++;
    _lastRefresh = AppClock.now();
    
    print('🔄 UI Health Monitor: Triggering AGGRESSIVE refresh #$_refreshCount');
    onAggressiveRefreshNeeded?.call();
  }

  /// Manually notify that UI was refreshed
  void notifyUIRefreshed() {
    _lastRefresh = AppClock.now();
    print('✅ UI Health Monitor: UI refresh acknowledged');
  }

  @visibleForTesting
  bool get isMonitoring => _isMonitoring;

  /// Dispose the service
  void dispose() {
    stopMonitoring();
    onUIRefreshNeeded = null;
    onAggressiveRefreshNeeded = null;
    print('🔍 UI Health Monitor disposed');
  }
}
