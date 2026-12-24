import 'package:cuddly_waffle/services/notification_service.dart';

/// Records what would reach macOS.
class FakeSystem implements SystemNotifications {
  bool ready = true;
  bool enabled = false;
  bool promptAnswer = false;
  int prompts = 0;
  final List<(int, String, String?, String)> shown = [];
  void Function(String?)? onTap;

  @override
  Future<bool> ensureReady(void Function(String?) handler) async {
    onTap = handler;
    return ready;
  }

  @override
  Future<bool> isEnabled() async => enabled;

  @override
  Future<bool> requestPermission() async {
    prompts++;
    enabled = promptAnswer;
    return enabled;
  }

  @override
  Future<void> show(int id, String title, String? body, String payload) async {
    shown.add((id, title, body, payload));
  }

  @override
  Future<void> cancelAll() async => shown.clear();
}
