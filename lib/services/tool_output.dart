import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';

/// The locale in which the tools of macOS are asked. Every Mac has it.
const String toolLocale = 'en_US.UTF-8';

/// The environment a tool is started with, made from the one of this app,
/// [parent]: the same, but with [toolLocale] in the place of whatever it says
/// about language.
///
/// An app that macOS starts has no LANG and no LC_ variable at all, and then
/// lsof and ps write every letter outside ASCII in a notation of their own:
/// "Dự" becomes `D\xe1\xbb\xb1` in lsof and `DM-aM-;M-1` in ps. A folder with
/// such a name was not known again in what they print, so a program that
/// used it was not seen. With a UTF-8 locale both write the letters
/// themselves. A terminal has one, which is why this does not show there.
Map<String, String> toolEnvironment(Map<String, String> parent) => {
  for (final MapEntry(:key, :value) in parent.entries)
    if (key != 'LANG' && !key.startsWith('LC_')) key: value,
  'LC_ALL': toolLocale,
};

/// The environment of this app. Tests put another one here: where they run,
/// a locale is set, and that would hide what an app started by macOS gets.
@visibleForTesting
Map<String, String> Function() environmentOfApp = _environmentOfProcess;

Map<String, String> _environmentOfProcess() => Platform.environment;

/// What a tool prints, or null when it fails to run or takes too long. The
/// tool runs with [toolEnvironment], whatever this app was started with.
Future<String?> outputOf(String tool, List<String> arguments) async {
  Process? process;
  var killed = false;
  try {
    process = await Process.start(
      tool,
      arguments,
      environment: toolEnvironment(environmentOfApp()),
      includeParentEnvironment: false,
    );
    unawaited(process.stderr.drain<void>());
    final timer = Timer(const Duration(seconds: 30), () {
      killed = true;
      process!.kill(ProcessSignal.sigkill);
    });
    final text = await const Utf8Decoder(
      allowMalformed: true,
    ).bind(process.stdout).join();
    await process.exitCode;
    timer.cancel();
    return killed ? null : text;
  } catch (e) {
    debugPrint('$tool failed: $e');
    process?.kill(ProcessSignal.sigkill);
    return null;
  }
}
