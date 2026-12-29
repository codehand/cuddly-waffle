import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/ui/ui_strings.dart';

import '../support/preferences_export.dart';
import '../support/whole_app.dart';
import '../ui/support/harness.dart';

/// Not a test, but a tool: draws the interface with somebody's real data,
/// without starting the app and without touching that data.
///
///     defaults export \
///       ~/Library/Preferences/io.github.codehand.brainrot.plist /tmp/brainrot.plist
///     BRAINROT_EXPORT=/tmp/brainrot.plist BRAINROT_IMAGES=/tmp/brainrot \
///       flutter test test/tools/export_preview_test.dart
///
/// The export is loaded into the store that exists only in this process. The
/// time is the end of its last record. No process of the Mac is asked, and no
/// notification sent. The images are the only thing written; a folder inside
/// a git repository is refused, so that real data never gets into one.
void main() {
  const exportVariable = 'BRAINROT_EXPORT';
  const imagesVariable = 'BRAINROT_IMAGES';
  final exportPath = Platform.environment[exportVariable];
  final imagesPath = Platform.environment[imagesVariable];

  group('tool', () {
    testWidgets('writes images of the interface with exported data', (
      tester,
    ) async {
      if (imagesPath == null) fail('Set $imagesVariable to a folder');
      for (final path in [exportPath!, imagesPath]) {
        if (_isInRepository(path)) {
          fail('$path is in a git repository. Real data must stay out of it.');
        }
      }
      final export = PreferencesExport.read(File(exportPath));
      final folder = Directory(imagesPath)..createSync(recursive: true);

      await tester.runAsync(loadFonts);
      debugDisableShadows = false;
      try {
        final app = await WholeApp.startWith(
          tester,
          export.values,
          at: export.lastMoment,
        );

        Future<void> write(String name) async {
          for (final width in [1000, 700]) {
            tester.view
              ..physicalSize = Size(width * 2, 1400)
              ..devicePixelRatio = 2;
            await app.settle();
            // They would cover the score.
            final notices = app.shell.notices;
            notices.notices.forEach(notices.dismiss);
            await app.settle();
            await tester.runAsync(
              () async => File(
                '${folder.path}/${name}_$width.png',
              ).writeAsBytesSync(await _image(tester)),
            );
          }
        }

        await write('day');
        await app.go(UiStrings.week);
        await write('week');
        await app.go(UiStrings.month);
        await write('month');
        await app.go(UiStrings.rules);
        await write('apps_and_rules');
        for (final (index, day) in _twoPastDays(app).indexed) {
          app.shell.openDay(day);
          await app.settle();
          await write('past_day_${index + 1}');
        }
        await app.close();
      } finally {
        debugDisableShadows = true;
      }
    });
  }, skip: exportPath == null ? 'A tool; needs $exportVariable' : null);
}

/// The last day with data, and one that looks different: the latest whose
/// records are gone, or the oldest of all.
List<DateTime> _twoPastDays(WholeApp app) {
  final history = app.shell.today.history!;
  final days = <DateTime>[];
  for (
    var day = history.before(history.today);
    day != null;
    day = history.before(day)
  ) {
    days.add(day);
  }
  if (days.length < 2) return days;
  return [
    days.first,
    days
        .skip(1)
        .firstWhere(
          (day) => history.of(day).summary == null,
          orElse: () => days.last,
        ),
  ];
}

/// The whole window, as the image tests see it.
Future<List<int>> _image(WidgetTester tester) async {
  final view = tester.binding.renderViews.single;
  final layer = view.debugLayer! as OffsetLayer;
  final image = await layer.toImage(view.paintBounds);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return png!.buffer.asUint8List();
}

bool _isInRepository(String path) {
  var place = Directory(path).absolute;
  while (!place.existsSync()) {
    place = place.parent;
  }
  place = Directory(place.resolveSymbolicLinksSync());
  while (true) {
    if (FileSystemEntity.typeSync('${place.path}/.git') !=
        FileSystemEntityType.notFound) {
      return true;
    }
    if (place.path == place.parent.path) return false;
    place = place.parent;
  }
}
