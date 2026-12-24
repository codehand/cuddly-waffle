import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';

/// What a tool prints, or null when it fails to run or takes too long.
Future<String?> outputOf(String tool, List<String> arguments) async {
  Process? process;
  var killed = false;
  try {
    process = await Process.start(tool, arguments);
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
