import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/i18n/language.dart';
import 'package:cuddly_waffle/ui/tabular_text.dart';
import 'package:cuddly_waffle/ui/volume_model.dart';

import '../volume_view_golden_test.dart'
    show
        sampleClosedProject,
        sampleDocker,
        sampleFolders,
        sampleProjects,
        sampleSearchFolders;

/// Every text on screen now: what is drawn, what screen readers say, and the
/// tooltips, also of what lies outside the visible part of a list.
Set<String> textsOnScreen(WidgetTester tester) {
  final texts = <String>{};
  void add(String? text) {
    // They tell where a line may break; there is nothing to see.
    final shown = text?.replaceAll(RegExp('[\u200B\u2060]'), '').trim() ?? '';
    if (shown.isNotEmpty) texts.add(shown);
  }

  // Icons are letters of a font of their own.
  bool isIcon(RenderParagraph paragraph) =>
      paragraph.text.style?.fontFamily == 'MaterialIcons';
  void visit(Element element) {
    final widget = element.widget;
    if (widget is Tooltip) add(widget.message);
    if (widget is TabularText) add(widget.text);
    if (widget is TextField) add(widget.decoration?.hintText);
    final renderObject = element is RenderObjectElement
        ? element.renderObject
        : null;
    if (renderObject is RenderParagraph && !isIcon(renderObject)) {
      add(renderObject.text.toPlainText(includeSemanticsLabels: false));
    }
    if (renderObject is RenderEditable) add(renderObject.plainText);
    element.visitChildren(visit);
  }

  tester.binding.rootElement!.visitChildren(visit);

  void read(SemanticsNode node) {
    final data = node.getSemanticsData();
    // One line for each thing that was merged into it.
    for (final said in [data.label, data.value, data.hint, data.tooltip]) {
      said.split('\n').forEach(add);
    }
    node.visitChildren((child) {
      read(child);
      return true;
    });
  }

  final root =
      tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode;
  if (root != null) read(root);
  return texts;
}

/// Texts that are not in the fonts of [language], such as those of a style that
/// was kept from the language before. macOS would still find some font, in
/// another shape or weight.
List<String> textsInOtherFonts(WidgetTester tester, UiLanguage language) {
  final wrong = <String>[];
  void check(InlineSpan span, TextStyle outer) {
    final style = outer.merge(span.style);
    final text = span is TextSpan ? span.text ?? '' : '';
    if (RegExp(r'\p{L}', unicode: true).hasMatch(text) &&
        style.fontFamily != 'MaterialIcons') {
      final weight = style.fontVariations?.firstOrNull;
      final hasWeight =
          weight?.axis == 'wght' && weight?.value == style.fontWeight?.value;
      final fits =
          hasWeight &&
          switch (language) {
            UiLanguage.ru => style.fontFamily == 'Onest',
            UiLanguage.ja =>
              style.fontFamily == 'Be Vietnam Pro' &&
                  (style.fontFamilyFallback ?? []).contains('Hiragino Sans') &&
                  style.locale?.languageCode == 'ja',
            _ => style.fontFamily == 'Be Vietnam Pro',
          };
      if (!fits) wrong.add('"$text" in ${style.fontFamily} $weight');
    }
    if (span is TextSpan) {
      for (final child in span.children ?? const <InlineSpan>[]) {
        check(child, style);
      }
    }
  }

  void visit(Element element) {
    final renderObject = element is RenderObjectElement
        ? element.renderObject
        : null;
    if (renderObject is RenderParagraph) {
      check(renderObject.text, const TextStyle());
    }
    if (renderObject is RenderEditable && renderObject.text != null) {
      check(renderObject.text!, const TextStyle());
    }
    final widget = element.widget;
    if (widget is TabularText) {
      check(
        TextSpan(text: widget.text, style: widget.style),
        const TextStyle(),
      );
    }
    element.visitChildren(visit);
  }

  tester.binding.rootElement!.visitChildren(visit);
  return wrong;
}

/// Labels that are cut off or drawn over what stands beside them. Names of
/// apps and images may end in "…"; [names] says which.
List<String> cutOffLabels(WidgetTester tester, {required Set<String> names}) {
  final cut = <String>[];
  final window = tester.view.physicalSize / tester.view.devicePixelRatio;

  void visit(Element element) {
    final widget = element.widget;
    if (widget is Offstage && widget.offstage) return;
    final renderObject = element.renderObject;
    if (widget is TabularText && renderObject is RenderBox) {
      final needed = TabularLine(widget.text, widget.style).size.width;
      final place = _roomFor(element) ?? renderObject.size.width;
      if (needed > place + 0.5) {
        cut.add('"${widget.text}" needs $needed of $place');
      }
    }
    if (element is RenderObjectElement && renderObject is RenderParagraph) {
      final text = renderObject.text.toPlainText();
      if (!names.any((name) => text.contains(name))) {
        final needed = renderObject.softWrap
            ? renderObject.getMinIntrinsicWidth(double.infinity)
            : renderObject.getMaxIntrinsicWidth(double.infinity);
        if (needed > renderObject.size.width + 0.5) {
          cut.add('"$text" needs $needed of ${renderObject.size.width}');
        } else if (renderObject.didExceedMaxLines) {
          cut.add('"$text" is shortened');
        }
        if (_isBrokenInPhrase(renderObject)) {
          cut.add('"$text" breaks inside a phrase');
        }
        final right = renderObject
            .localToGlobal(Offset(renderObject.size.width, 0))
            .dx;
        if (right > window.width + 0.5 && !_scrollsSideways(element)) {
          cut.add('"$text" ends at $right');
        }
      }
    }
    element.visitChildren(visit);
  }

  tester.binding.rootElement!.visitChildren(visit);
  return cut;
}

/// Whether a Japanese headline breaks its line where it is held together.
bool _isBrokenInPhrase(RenderParagraph paragraph) {
  final text = paragraph.text.toPlainText();
  if (!text.contains('\u2060')) return false;
  final lines = TextPainter(
    text: paragraph.text,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: paragraph.size.width);
  try {
    for (var at = 0; at < text.length;) {
      final end = lines.getLineBoundary(TextPosition(offset: at)).end;
      if (end >= text.length) return false;
      if ('${text[end - 1]}${text[end]}'.contains('\u2060')) return true;
      at = end + 1;
    }
    return false;
  } finally {
    lines.dispose();
  }
}

/// The width of the column that a number stands in, if that is fixed.
double? _roomFor(Element element) {
  double? room;
  var steps = 0;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is SizedBox && widget.width != null && widget.width!.isFinite) {
      room = widget.width;
    }
    return room == null && ++steps < 6;
  });
  return room;
}

/// Whether a wide table can be moved to see the rest of it.
bool _scrollsSideways(Element element) {
  var scrolls = false;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    scrolls =
        widget is SingleChildScrollView &&
        widget.scrollDirection == Axis.horizontal;
    return !scrolls;
  });
  return scrolls;
}

final RegExp _vietnamese = RegExp(
  '[àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵđ]',
  caseSensitive: false,
);
final RegExp _japanese = RegExp(r'[\u3040-\u30FF\u4E00-\u9FFF]');
final RegExp _russian = RegExp(r'[\u0400-\u04FF]');
final RegExp _latinWord = RegExp(r"[A-Za-z][A-Za-z'’]*");

/// What is wrong with [text] in [language], or null.
///
/// [names] are apps, programs, files, commands and paths, which no language
/// translates. Everything else must be in the language itself.
String? strangeIn(
  UiLanguage language,
  String text, {
  required Iterable<String> names,
}) {
  if (RegExp(r'[{}<>$]|\bnull\b|\\').hasMatch(
    // Under one minute: "<1m".
    text.replaceAll(RegExp(r'<(?=1\S)'), ''),
  )) {
    return 'a placeholder is left over';
  }
  var rest = text;
  // The longest first: "Google Chrome" before "Google".
  final known = [...names, for (final other in UiLanguage.values) other.ownName]
    ..sort((a, b) => b.length.compareTo(a.length));
  for (final name in known) {
    rest = rest.replaceAll(
      RegExp('(?<![A-Za-z])${RegExp.escape(name)}(?![A-Za-z])'),
      ' ',
    );
  }
  if (language != UiLanguage.ja && _japanese.hasMatch(rest)) {
    return 'Japanese is left';
  }
  if (language != UiLanguage.ru && _russian.hasMatch(rest)) {
    return 'Russian is left';
  }
  if (language == UiLanguage.vi) return null;
  if (_vietnamese.hasMatch(rest)) return 'Vietnamese is left';
  if (language == UiLanguage.en) {
    final foreign = RegExp(r'[^\x20-\x7E\u00A0…“”‘’·≈–—›−\n]').firstMatch(rest);
    return foreign == null ? null : '"${foreign.group(0)}" is not English';
  }
  final word = _latinWord.firstMatch(rest);
  return word == null ? null : '"${word.group(0)}" is not translated';
}

/// Names that no language translates, in the interface itself.
const List<String> untranslated = [
  'brainrot', 'macOS', 'Mac', 'Finder', 'System Events', 'CPU', 'B', 'KB',
  'MB', 'GB', '°C', 'APFS', 'npx playwright install',
  'xcrun simctl delete unavailable', 'Device Manager', //
  // Programs whose caches the storage tab knows, and what they are made of
  'Go', 'Gradle', 'Kotlin', 'npm', 'npx', 'uv', 'Bun', 'Homebrew',
  'goimports', 'Electron', 'electron-builder', 'pip', 'pnpm', 'Xcode',
  'Claude', 'Android', 'Android Studio', 'iOS', 'Codex', 'codebase-memory',
  'Playwright', 'Docker', 'OrbStack', 'docker', 'Chrome', 'Puppeteer',
  'Camoufox', 'Claude Code', 'claude', 'npx puppeteer browsers install',
  'python3 -m camoufox fetch', 'npx camoufox-js fetch', 'camoufox-js',
  'Python', 'Camoucat', 'camoucat', 'python3 -m camoucat fetch',
  'npx camoucat fetch', 'Camoucat Pro', 'pro/profiles', 'Playwright MCP', //
  // Unity, the folders of its projects and the file that says one is open
  'Unity', 'Library', 'Assets', 'Packages', 'ProjectSettings', 'UserSettings',
  'Build', 'Temp/UnityLockfile', '~/Library', //
  // A place outside the home folder, and what macOS 15 calls its own things
  '/private/tmp', '~/Library/Application Support/com.example.brainrot',
  '~/Library/Preferences/com.example.brainrot.plist',
  'Apple Intelligence',
  'Siri',
  'Image Playground',
];

/// Names in the made-up data of the tests.
final List<String> madeUpNames = [
  'Orca', 'Google Chrome', 'Safari', 'Code', 'Slack', 'Signal', 'Telegram',
  'Zalo', 'Terminal', 'Tailscale', 'Tailscale Network Extension', 'Postman',
  'NoSQLBooster for MongoDB', 'Notes', 'Spotify', 'Preview',
  'System Settings', 'AcmeMac', 'Activity Monitor',
  'Adobe Photoshop Lightroom Classic (Beta)', 'QuilloAgent', 'ChatGPT',
  'OrbStack Helper', 'node', 'python3.12', 'latest', 'Code Helper', //
  'acme-shop-web-1', 'acme-shop-web-2', 'acme-shop-web:old', 'xyz', 'x', //
  for (final entry in volumeCatalog) ...[
    for (final path in entry.paths) '~/$path',
    if (entry.patternParent != null)
      '~/${entry.patternParent}/*${entry.patternSuffix}',
    if (entry.nested case final nested?) '~/${nested.root}/${nested.shown}',
    if (entry.downloads case final downloads?) '~/${downloads.parent}',
    if (entry.versions case final versions?) '~/${versions.folder}',
    ...?entry.outside?.roots,
  ],
  for (final image in sampleDocker.images) ...[image.title, ...image.names],
  for (final folder in sampleFolders) folder.name,
  // The made-up Unity projects: their folders, and what their rows call them.
  for (final folder in sampleSearchFolders) '~/$folder',
  for (final project in [...sampleProjects, sampleClosedProject]) ...[
    '~/${project.relative}',
    '~/${project.library}',
  ],
  ...unityTitles([...sampleProjects, sampleClosedProject]).values,
];
