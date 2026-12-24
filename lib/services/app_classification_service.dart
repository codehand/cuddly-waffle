import 'storage_service.dart';

/// How an app counts towards the health score's productivity measures.
enum AppClassification { productive, neutral, distracting }

/// Stores the user's own classification of apps as productive, neutral or
/// distracting.
///
/// An entry here always wins over the built-in default lists in
/// HealthScoreService. A change takes effect the next time a health score
/// is calculated; already stored scores are left as they are.
class AppClassificationService {
  static AppClassificationService? _instance;
  static AppClassificationService get instance =>
      _instance ??= AppClassificationService._();
  AppClassificationService._();

  final StorageService _storage = StorageService.instance;

  static const String _overridesKey = 'app_classification_overrides';

  /// The user's choices, keyed by the app name as it appears in usage records.
  Future<Map<String, AppClassification>> getOverrides() async {
    final data = await _storage.getData(_overridesKey);
    if (data is! Map) return {};

    final overrides = <String, AppClassification>{};
    for (final entry in data.entries) {
      final classification = _classificationFromName(entry.value);
      if (classification != null) {
        overrides[entry.key.toString()] = classification;
      }
    }
    return overrides;
  }

  Future<void> setOverride(
    String appName,
    AppClassification classification,
  ) async {
    final overrides = await getOverrides();
    overrides[appName] = classification;
    await _saveOverrides(overrides);
  }

  Future<void> _saveOverrides(Map<String, AppClassification> overrides) async {
    await _storage.saveData(
      _overridesKey,
      overrides.map((app, classification) =>
          MapEntry(app, classification.name)),
    );
  }

  static AppClassification? _classificationFromName(dynamic name) {
    for (final value in AppClassification.values) {
      if (value.name == name) return value;
    }
    return null;
  }
}
