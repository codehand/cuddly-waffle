import 'package:flutter/material.dart';
import '../i18n/language.dart';
import 'day_model.dart';

/// Colours of the interface, taken from docs/design/day-strip.html.
abstract final class UiColors {
  static const Color background = Color(0xFFF4F6F9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF121722);
  static const Color muted = Color(0xFF576071);
  static const Color line = Color(0xFFDCE1E9);

  /// Empty part of a strip.
  static const Color track = Color(0xFFE9EDF2);

  /// Behind the segments of the zoom control.
  static const Color control = Color(0xFFE5E9EF);

  /// Outline of a planned session.
  static const Color planned = Color(0xFF7B8596);

  static const Color work = Color(0xFF1F5BD8);
  static const Color distracting = Color(0xFFE8572F);
  static const Color other = Color(0xFFA9B2BF);

  /// Highlighter behind times in a headline.
  static const Color workHighlight = Color(0x421F5BD8);
  static const Color totalHighlight = Color(0xFFD6DCE5);

  static const Color tooltip = Color(0xFF12161F);

  // The dark screen of a running focus session. Its background is [ink].
  static const Color sessionTrack = Color(0xFF272E3D);
  static const Color sessionMuted = Color(0xFFA5AFC0);
  static const Color sessionLine = Color(0xFF4A5468);

  static Color ofGroup(AppGroup group) => switch (group) {
    AppGroup.work => work,
    AppGroup.distracting => distracting,
    AppGroup.other => other,
  };

  /// The strip of the Mac's temperature, from the coolest to the hottest:
  /// one hue that only gets darker, in even steps, since it shows how much
  /// and not what kind. It is neither blue nor orange, which mean work and
  /// distraction; every step is told apart from both, also by eyes that
  /// confuse red and green.
  ///
  /// The first step is pale on purpose: it stands for a processor cooler
  /// than a Mac at rest, so that an ordinary hour is calm and a hot one
  /// stands out. From the second step on, where the levels of macOS begin,
  /// a step has twice the contrast of [track], which is what an hour without
  /// a reading shows.
  static const List<Color> heat = [
    Color(0xFFEFC1DE),
    Color(0xFFDD86C1),
    Color(0xFFC449A2),
    Color(0xFF952279),
    Color(0xFF60104C),
  ];

  /// The colour at [share] of the way through [heat], 0 to 1.
  static Color heatAt(double share) {
    final place = share.clamp(0.0, 1.0) * (heat.length - 1);
    final step = place.floor().clamp(0, heat.length - 2);
    return Color.lerp(heat[step], heat[step + 1], place - step)!;
  }
}

/// Text styles of the interface, in the font of the current language. Colours
/// are ink unless the name says otherwise; use copyWith for the dark session
/// screen, and [UiWeight.weight] for another weight.
abstract final class UiText {
  static TextStyle get body => _now.body;
  static TextStyle get medium => _now.medium;
  static TextStyle get semibold => _now.semibold;
  static TextStyle get muted => _now.muted;

  /// The line above a headline: date or name of the view.
  static TextStyle get eyebrow => _now.eyebrow;

  /// Title of a panel.
  static TextStyle get title => _now.title;

  /// Legends and secondary lines.
  static TextStyle get small => _now.small;

  /// Hours under a strip.
  static TextStyle get axis => _now.axis;

  /// Fonts for names in every language at once, as in the choice of the
  /// language. Elsewhere macOS finds the font for a letter that ours lack.
  static const List<String> everyScript = [_onest, _hiragino];

  /// Only the weight, for a part of a text.
  static TextStyle weightOnly(FontWeight weight) =>
      TextStyle(fontWeight: weight, fontVariations: _variationsOf(weight));

  static const String _beVietnam = 'Be Vietnam Pro';

  /// Has Cyrillic, Latin and Vietnamese letters: in Russian the whole
  /// interface uses it, so that letters and digits of a sentence match.
  static const String _onest = 'Onest';

  /// Part of macOS, for Japanese; too large to bring along.
  static const String _hiragino = 'Hiragino Sans';

  static String get _family => switch (Language.instance.current) {
    UiLanguage.ru => _onest,
    _ => _beVietnam,
  };

  /// Onest is one file with every weight in it, and Flutter picks the weight of
  /// such a font only through its variations. Every style has them, since the
  /// other languages use Onest for Cyrillic names.
  static List<FontVariation> _variationsOf(FontWeight weight) => [
    FontVariation.weight(weight.value.toDouble()),
  ];

  static _Styles get _now => _styles[Language.instance.current] ??= _Styles(
    family: _family,
    fallback: switch (Language.instance.current) {
      // Onest first: Hiragino has Cyrillic too, every letter as wide as a kanji.
      UiLanguage.ja => everyScript,
      UiLanguage.ru => null,
      _ => const [_onest],
    },
    // Without it macOS may draw kanji in their Chinese form.
    locale: Language.instance.current == UiLanguage.ja
        ? Language.instance.current.locale
        : null,
  );
  static final Map<UiLanguage, _Styles> _styles = {};
}

/// The styles of one language.
class _Styles {
  _Styles({
    required String family,
    required List<String>? fallback,
    required Locale? locale,
  }) : body = TextStyle(
         fontFamily: family,
         fontFamilyFallback: fallback,
         locale: locale,
         fontSize: 13,
         height: 1.45,
         leadingDistribution: TextLeadingDistribution.even,
         fontWeight: FontWeight.w400,
         fontVariations: UiText._variationsOf(FontWeight.w400),
         color: UiColors.ink,
         letterSpacing: 0,
         decoration: TextDecoration.none,
       );

  final TextStyle body;
  late final TextStyle medium = body.weight(FontWeight.w500);
  late final TextStyle semibold = body.weight(FontWeight.w600);
  late final TextStyle muted = body.copyWith(color: UiColors.muted);
  late final TextStyle eyebrow = medium.copyWith(color: UiColors.muted);
  late final TextStyle title = body
      .copyWith(fontSize: 19, letterSpacing: -0.19)
      .weight(FontWeight.w700);
  late final TextStyle small = muted.copyWith(fontSize: 12);
  late final TextStyle axis = muted.copyWith(fontSize: 11);
}

extension UiWeight on TextStyle {
  /// Another weight. copyWith(fontWeight: ...) alone does nothing in Russian.
  TextStyle weight(FontWeight weight) => copyWith(
    fontWeight: weight,
    fontVariations: UiText._variationsOf(weight),
  );
}

/// Theme of the new interface.
///
/// Screens from before the redesign keep their own theme; see places.dart.
ThemeData uiTheme() {
  const scheme = ColorScheme.light(
    primary: UiColors.ink,
    onPrimary: UiColors.surface,
    secondary: UiColors.work,
    onSecondary: UiColors.surface,
    surface: UiColors.surface,
    onSurface: UiColors.ink,
    outline: UiColors.line,
    error: UiColors.distracting,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: UiText.body.fontFamily,
    fontFamilyFallback: UiText.body.fontFamilyFallback,
    scaffoldBackgroundColor: UiColors.background,
    splashFactory: NoSplash.splashFactory,
    visualDensity: VisualDensity.standard,
    dividerColor: UiColors.line,
    textTheme: TextTheme(
      bodyLarge: UiText.body,
      bodyMedium: UiText.body,
      bodySmall: UiText.small,
      titleMedium: UiText.title,
      labelLarge: UiText.medium,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: UiColors.tooltip,
        borderRadius: BorderRadius.circular(6),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      textStyle: UiText.medium.copyWith(
        fontSize: 12,
        height: 1.35,
        color: UiColors.surface,
      ),
      waitDuration: const Duration(milliseconds: 300),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: const WidgetStatePropertyAll(UiColors.surface),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(8),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(4)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: const BorderSide(color: UiColors.line),
          ),
        ),
      ),
    ),
    menuButtonTheme: MenuButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(0, 32)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 10),
        ),
        textStyle: WidgetStatePropertyAll(UiText.medium),
        foregroundColor: const WidgetStatePropertyAll(UiColors.ink),
        overlayColor: const WidgetStatePropertyAll(UiColors.track),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        ),
      ),
    ),
  );
}
