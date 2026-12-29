import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Locale, WidgetsBinding;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import '../services/storage_service.dart';
import 'strings.g.dart';

/// What macOS calls its own things, such as System Settings.
typedef MacNames = Translations$macos$vi;

/// The languages of the app.
enum UiLanguage {
  vi('Tiếng Việt', AppLocale.vi),
  en('English', AppLocale.en),
  ja('日本語', AppLocale.ja),
  ru('Русский', AppLocale.ru);

  const UiLanguage(this.ownName, this._texts);

  /// What the language calls itself, whichever one is on.
  final String ownName;
  final AppLocale _texts;

  Locale get locale => Locale(name);

  static UiLanguage? _of(String languageTag) =>
      values.asNameMap()[languageTag.split(RegExp('[-_]')).first.toLowerCase()];
}

/// Which language the app speaks, and the one the Mac speaks.
///
/// Everything asks for its text while it is being drawn or sent, so a change
/// of language only has to make it ask again: UiApp rebuilds the whole
/// window, MenuBarService sends its item anew. Keep no text in a field.
class Language extends ChangeNotifier {
  Language._() {
    LocaleSettings.instance.loadAllLocalesSync();
    LocaleSettings.setPluralResolverSync(
      locale: AppLocale.ru,
      cardinalResolver: _russianPlural,
    );
    LocaleSettings.setPluralResolverSync(
      locale: AppLocale.ja,
      // The package never asks for "zero" in Japanese, but none at all can be
      // another sentence there too.
      cardinalResolver: (n, {zero, one, two, few, many, other}) =>
          n == 0 ? zero ?? other! : other!,
    );
    // The names of days and months for DateFormat, in every language. The
    // interface loads them for its own widgets as well, but only once.
    unawaited(GlobalMaterialLocalizations.delegate.load(const Locale('en')));
  }

  /// The rule of the package, except that it asks for "other" with 0, where
  /// Russian says the same as with 5: "0 приложений".
  static String _russianPlural(
    num n, {
    String? zero,
    String? one,
    String? two,
    String? few,
    String? many,
    String? other,
  }) {
    if (n == 0 && zero != null) return zero;
    final ten = n % 10;
    final hundred = n % 100;
    final form = ten == 1 && hundred != 11
        ? one
        : ten >= 2 && ten <= 4 && (hundred < 12 || hundred > 14)
        ? few
        : many;
    return form ?? other!;
  }

  static final Language instance = Language._();

  /// Kept apart from RecordedData.keys: deleting what was recorded leaves
  /// the settings alone.
  static const String storageKey = 'ui_language';
  static const String _likeMac = 'mac';

  @visibleForTesting
  static const MethodChannel channel = MethodChannel('brainrot/language');

  /// With data but without a choice the app stays Vietnamese, also on an
  /// English Mac: an update must not change the language of an app somebody is
  /// used to. A new copy follows the Mac instead; see [load].
  static const UiLanguage _default = UiLanguage.vi;

  /// What was chosen in "App và quy tắc". Null follows the Mac.
  UiLanguage? get choice => _choice;
  UiLanguage? _choice = _default;

  /// The language of every text now.
  UiLanguage get current => _current;
  UiLanguage _current = _default;

  /// The languages the Mac itself is set to, as "en-AE", first choice first.
  /// Null until it has answered.
  List<String>? _ofMac;

  /// What was stored, and what the Mac speaks. Nothing waits for the Mac.
  ///
  /// Has to run before anything else is stored: only an empty store says that
  /// the app is new here. It then follows the Mac, and that is stored at once,
  /// because at the next start there is data.
  Future<void> load() async {
    final storage = StorageService.instance;
    var isNew = false;
    try {
      final stored = await storage.getData(storageKey);
      isNew = stored == null && (await storage.getKeys()).isEmpty;
      _choice = isNew || stored == _likeMac
          ? null
          : UiLanguage.values.asNameMap()[stored] ?? _default;
    } catch (e) {
      debugPrint('Reading the language failed: $e');
    }
    _apply();
    if (isNew) {
      try {
        await storage.saveData(storageKey, _likeMac);
      } catch (e) {
        debugPrint('Storing the language failed: $e');
      }
    }
    unawaited(askMac());
  }

  /// Takes effect at once. Null follows the Mac.
  Future<void> choose(UiLanguage? language) async {
    _choice = language;
    _apply();
    await StorageService.instance.saveData(
      storageKey,
      language?.name ?? _likeMac,
    );
  }

  /// The languages of the Mac may have changed.
  Future<void> askMac() async {
    if (languagesOfMacForTesting == null) {
      try {
        _ofMac = await channel.invokeListMethod<String>('languagesOfMac');
      } catch (e) {
        // No native side: tests, or another platform.
      }
    }
    _apply();
  }

  /// Tells everybody only when something they show has changed: a text, a name
  /// of macOS, or what the setting says was chosen.
  void _apply() {
    final current = _choice ?? _firstOfMac();
    final state = (_choice, current, namesOfMac);
    if (state == _applied) return;
    _applied = state;
    _current = current;
    LocaleSettings.setLocaleSync(current._texts);
    notifyListeners();
  }

  (UiLanguage?, UiLanguage, MacNames)? _applied;

  static List<Locale> get _ofApp =>
      WidgetsBinding.instance.platformDispatcher.locales;

  /// The first language of the Mac that the app has, otherwise English. macOS
  /// can also set a language for this app alone (System Settings, Language &
  /// Region, Applications); then that one comes first here.
  static UiLanguage _firstOfMac() {
    for (final locale in _ofApp) {
      if (UiLanguage._of(locale.languageCode) case final language?) {
        return language;
      }
    }
    return UiLanguage.en;
  }

  /// What macOS calls its own things: always in the language of the Mac,
  /// because that is what stands in System Settings, whichever language the
  /// app speaks. English when the Mac speaks none of the app's languages.
  MacNames get namesOfMac {
    final languages =
        languagesOfMacForTesting ??
        _ofMac ??
        [for (final locale in _ofApp) locale.languageCode];
    // Only the first: a Mac in French shows French, not its second language.
    final language = languages.isEmpty ? null : UiLanguage._of(languages.first);
    return (language ?? UiLanguage.en)._texts.translations.macos;
  }

  /// Stands in for the Mac in tests.
  @visibleForTesting
  static List<String>? languagesOfMacForTesting;

  /// Back to how the app starts without anything stored, or with [choice];
  /// touches no store.
  @visibleForTesting
  void reset([UiLanguage? choice = _default]) {
    _choice = choice;
    _ofMac = null;
    _apply();
  }

  /// A date in the current language, by a pattern from its translations.
  String formatDate(String pattern, DateTime date) =>
      DateFormat(pattern, _current.name).format(date);

  /// "4.737" in Vietnamese, "4,737" in English.
  String formatNumber(int number) =>
      NumberFormat.decimalPattern(_current.name).format(number);

  /// "6,5" in Vietnamese, "6.5" in English.
  String formatDecimal(double number) =>
      NumberFormat('0.0', _current.name).format(number);
}
