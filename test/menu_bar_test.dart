import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cuddly_waffle/services/menu_bar_service.dart';
import 'package:cuddly_waffle/services/tray_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('bundled assets', () {
    test('the fonts the menu bar panel loads are in the repository', () {
      // The native side builds the path itself, so a renamed file would only
      // show as the wrong font in the menu bar.
      final swift =
          File('macos/Runner/MenuBarPanelView.swift').readAsStringSync();
      final folder = RegExp(r'flutter_assets/(assets/[^"]+)')
          .firstMatch(swift)!
          .group(1)!;
      final fonts = RegExp(r'"([\w/-]+\.ttf)"')
          .allMatches(swift)
          .map((match) => match.group(1)!)
          .toSet();
      expect(fonts, hasLength(5));
      for (final font in fonts) {
        expect(File('$folder/$font').existsSync(), isTrue, reason: font);
      }
    });

    test('every asset entry in pubspec.yaml exists and is not empty', () {
      final lines = File('pubspec.yaml').readAsLinesSync();
      final entries = <String>[];
      var inAssets = false;
      for (final line in lines) {
        if (RegExp(r'^\s+assets:\s*$').hasMatch(line)) {
          inAssets = true;
          continue;
        }
        if (inAssets) {
          final item = RegExp(r'^\s+-\s+(\S+)\s*$').firstMatch(line);
          if (item != null) {
            entries.add(item.group(1)!);
          } else if (line.trim().isNotEmpty && !line.trim().startsWith('#')) {
            inAssets = false;
          }
        }
      }

      expect(entries, isNotEmpty,
          reason: 'pubspec.yaml is known to list the font licence');
      for (final entry in entries) {
        if (entry.endsWith('/')) {
          final dir = Directory(entry);
          expect(dir.existsSync(), isTrue,
              reason: '$entry is listed in pubspec.yaml but does not exist');
          expect(dir.listSync().whereType<File>(), isNotEmpty,
              reason: '$entry exists but holds no files, so git would not '
                  'keep it in a fresh clone');
        } else {
          expect(File(entry).existsSync(), isTrue,
              reason: '$entry is listed in pubspec.yaml but does not exist');
        }
      }
    });

    test('no asset used by the app is ignored by git', () {
      // A file ignored by git exists here but is missing from every clone.
      // It happened before: the macOS "Icon?" pattern also matched icons/.
      final paths = <String>{};
      for (final entry in Directory('assets')
          .listSync(recursive: true)
          .whereType<File>()) {
        paths.add(entry.path);
      }

      final result =
          Process.runSync('git', ['check-ignore', '--verbose', ...paths]);
      expect(result.exitCode == 0, isFalse,
          reason: 'assets ignored by git never reach a fresh clone:\n'
              '${result.stdout}');
    });
  });

  group('window service', () {
    test('a close only hides the window; the app stays reachable', () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final windowCalls = <MethodCall>[];
      messenger.setMockMethodCallHandler(const MethodChannel('window_manager'),
          (call) async {
        windowCalls.add(call);
        if (call.method == 'isPreventClose') return true;
        if (call.method == 'isMinimized') return false;
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(
            const MethodChannel('window_manager'), null);
      });

      await TrayService.instance.init();
      expect(TrayService.instance.isInitialized, isTrue);
      expect(windowCalls.map((call) => call.method),
          contains('setPreventClose'));

      // The red close button fires this; the window hides and leaves the
      // Dock, and nothing exits.
      windowCalls.clear();
      TrayService.instance.onWindowClose();
      await pumpEventQueue();
      final methods = windowCalls.map((call) => call.method).toList();
      expect(methods, contains('hide'));
      expect(methods, contains('setSkipTaskbar'));

      // The way back in, as the menu bar panel and menu use it.
      windowCalls.clear();
      await TrayService.instance.showFromBackground();
      expect(windowCalls.map((call) => call.method),
          containsAll(['show', 'focus', 'setSkipTaskbar']));
    });
  });

  group('menu bar channel', () {
    test('panel actions arrive from native and run the right handler',
        () async {
      final ran = <String>[];
      final service = MenuBarService.instance;
      await service.init();
      service.debugActions = {
        for (final action in ['open', 'quit', 'start', 'pause', 'resume', 'end'])
          action: () async => ran.add(action),
      };
      addTearDown(() => service.debugActions = null);

      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      Future<void> sendFromNative(String method, Object? arguments) async {
        await messenger.handlePlatformMessage(
          'brainrot/menu_bar',
          const StandardMethodCodec()
              .encodeMethodCall(MethodCall(method, arguments)),
          (_) {},
        );
      }

      await sendFromNative('action', 'open');
      await sendFromNative('action', 'start');
      await sendFromNative('action', 'quit');
      expect(ran, ['open', 'start', 'quit']);

      // The panel opening asks for nothing but must not break anything.
      await sendFromNative('panelWillOpen', null);
      expect(ran, ['open', 'start', 'quit']);
    });
  });
}
