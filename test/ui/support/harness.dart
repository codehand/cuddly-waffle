import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/ui/places.dart';
import 'package:cuddly_waffle/ui/shell_header.dart';
import 'package:cuddly_waffle/ui/ui_app.dart';

/// Loads the real fonts; without this, tests draw every letter as a box.
///
/// Texts that name no font get this one too, instead of the very wide test
/// font. Japanese comes from macOS, as it does in the app; only the weight of
/// buttons, unless [allJapaneseWeights], because these files are large.
///
/// The weights are those that macOS counts as regular, medium, semibold and
/// bold: W3 to W6. One difference to the app remains. Here the engine takes W3
/// for medium text although W4 is there, so on buttons and in table headers
/// the kanji are a little thinner in the images than on the screen.
Future<void> loadFonts({bool allJapaneseWeights = false}) async {
  Future<void> load(String family, List<String> paths) async {
    final loader = FontLoader(family);
    for (final path in paths) {
      loader.addFont(
        File(path).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
      );
    }
    await loader.load();
  }

  for (final family in ['Be Vietnam Pro', 'Roboto', 'FlutterTest']) {
    await load(family, [
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold'])
        'assets/fonts/be_vietnam_pro/BeVietnamPro-$weight.ttf',
    ]);
  }
  await load('Onest', ['assets/fonts/onest/Onest.ttf']);
  if (Platform.isMacOS) {
    await load('Hiragino Sans', [
      for (final weight in allJapaneseWeights ? [3, 4, 5, 6] : [4])
        '/System/Library/Fonts/ヒラギノ角ゴシック W$weight.ttc',
    ]);
  }
  await (FontLoader(
    'MaterialIcons',
  )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
}

/// Accepts tiny differences, such as edges smoothed in another way, and is
/// strict about everything one could see.
///
/// Text looks different on other systems, so the image tests run on macOS
/// only, like the app itself.
void useTolerantGoldens() {
  final current = goldenFileComparator;
  if (current is LocalFileComparator && current is! _TolerantComparator) {
    goldenFileComparator = _TolerantComparator(
      current.basedir.resolve('any_test.dart'),
    );
  }
}

/// A widget test that compares images: with the real shadows, which tests
/// otherwise replace by black outlines.
void goldenTest(String name, Future<void> Function(WidgetTester) body) {
  testWidgets(name, (tester) async {
    debugDisableShadows = false;
    try {
      await body(tester);
    } finally {
      debugDisableShadows = true;
    }
  }, skip: !Platform.isMacOS);
}

class _TolerantComparator extends LocalFileComparator {
  _TolerantComparator(super.testFile);

  static const double _tolerance = 0.002;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (result.passed || result.diffPercent <= _tolerance) return true;
    throw FlutterError(await generateFailureOutput(result, golden, basedir));
  }
}

/// Shows [child] in a window of [size], under the real header. The traffic
/// lights belong to macOS; the ones here only mark their place.
Future<void> pumpInWindow(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(1000, 700),
  AppPlace place = AppPlace.day,
  bool isDark = false,
  bool settles = true,
}) async {
  tester.view
    ..physicalSize = size * 2
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    UiApp(
      home: Scaffold(
        body: Column(
          children: [
            Stack(
              children: [
                ShellHeader(place: place, onGo: (_) {}, isDark: isDark),
                for (final (index, color) in const [
                  Color(0xFFFF5F57),
                  Color(0xFFFEBC2E),
                  Color(0xFF28C840),
                ].indexed)
                  Positioned(
                    left: 16 + 23.0 * index,
                    top: 23,
                    child: CircleAvatar(radius: 7, backgroundColor: color),
                  ),
              ],
            ),
            Expanded(child: child),
          ],
        ),
      ),
    ),
  );
  settles
      ? await tester.pumpAndSettle()
      : await tester.pump(const Duration(milliseconds: 500));
}

/// Compares the whole window with `goldens/[name].png` next to the test.
Future<void> expectGolden(String name) => expectLater(
  find.byType(MaterialApp),
  matchesGoldenFile('goldens/$name.png'),
);
