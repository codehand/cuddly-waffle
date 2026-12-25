import '../i18n/strings.g.dart';
import 'background_model.dart';
import 'headline.dart';
import 'ui_strings.dart';

/// Text of the "Chạy ngầm" view and its line in the Day view.
abstract final class BackgroundStrings {
  static String get place => t.background.place;

  // Headline
  static List<HeadlinePart> headline(int count) => HeadlinePart.of(
    t.background.headline(n: count, count: UiStrings.number(count)),
  );
  static List<HeadlinePart> get reading =>
      HeadlinePart.of(t.background.reading);
  static List<HeadlinePart> get unavailable =>
      HeadlinePart.of(t.background.unavailable);

  /// Said once, in plain words, under the headline.
  static String get cpuMeaning => t.background.cpuMeaning;
  static String sinceWhen(DateTime since) =>
      t.background.sinceWhen(time: UiStrings.clock(since));
  static String macOSLeftOut(int count) =>
      t.background.macOSLeftOut(n: count, count: UiStrings.number(count));
  static String get approximateMeaning => t.background.approximateMeaning;

  // Sorting and columns
  static String get sortLabel => t.background.sortLabel;
  static String sort(BackgroundSort sort) => switch (sort) {
    BackgroundSort.cpu => t.background.sort.cpu,
    BackgroundSort.memory => t.background.sort.memory,
    BackgroundSort.background => t.background.sort.background,
  };
  static String get columnApp => t.background.columnApp;
  static String get columnBackground => t.background.columnBackground;
  static String get columnCpu => t.background.columnCpu;
  static String get columnMemory => t.background.columnMemory;

  static String get notOpenedToday => t.background.notOpenedToday;

  /// The app looks closed, yet parts of it still run.
  static String get onlyHelpers => t.background.onlyHelpers;
  static String get runsAsSystem => t.background.runsAsSystem;
  static String get toolsRow => t.background.toolsRow;

  /// "3 tiến trình"
  static String processCount(int count) =>
      t.background.processCount(n: count, count: UiStrings.number(count));

  /// What a screen reader says of one app row.
  static String rowLabel(BackgroundRow row) => UiStrings.list([
    row.name,
    t.background.factBackground(time: UiStrings.durationWords(row.background)),
    t.background.factCpu(time: UiStrings.durationWords(row.cpu)),
    _memoryFact(row.memory, approximate: row.memoryIsApproximate),
    if (!row.openedToday) notOpenedToday,
    if (row.onlyHelpers) onlyHelpers,
  ]);

  /// Under an opened row: one of its processes.
  static String processLabel(ProcessSample process) => UiStrings.list([
    nameOfProcess(process),
    if (process.cpu case final cpu?)
      t.background.factCpu(time: UiStrings.durationWords(cpu)),
    if (process.memory case final held?)
      _memoryFact(held, approximate: process.memoryIsApproximate),
    if (process.runsAsSystem) runsAsSystem,
  ]);

  /// The row of everything that runs without an app.
  static String toolsRowLabel(
    int count, {
    required Duration cpu,
    required int memory,
    required bool approximate,
  }) => UiStrings.list([
    toolsRow,
    processCount(count),
    t.background.factCpu(time: shortTime(cpu)),
    _memoryFact(memory, approximate: approximate),
  ]);

  /// One of the tools in it.
  static String toolLabel(ProcessGroup tool) => UiStrings.list([
    tool.name,
    processCount(tool.processes.length),
    _memoryFact(tool.memory, approximate: tool.memoryIsApproximate),
    if (tool.runsAsSystem) runsAsSystem,
  ]);

  static String _memoryFact(int bytes, {required bool approximate}) =>
      t.background.factMemory(memory: memory(bytes, approximate: approximate));

  /// A process is shown by its executable name: "OrbStack Helper". A system
  /// extension's executable is named like its bundle id, so its bundle's
  /// name reads better: "Tailscale Network Extension".
  static String nameOfProcess(ProcessSample process) =>
      (process.bundlePath ?? '').endsWith('.systemextension')
      ? process.bundleName ?? process.executableName
      : process.executableName;

  /// The same line on a day of which nothing is known: only where it leads,
  /// to what runs unseen and to the Volume tab beside it.
  static String get openPlace => t.background.openPlace;

  // The line in the Day view: short, because it shares a row with
  // "Xem thêm ..." and is the only way into the view.
  static String dayLine(BackgroundLineFacts facts, {required bool isToday}) =>
      (isToday ? t.background.dayLine : t.background.pastDayLine)(
        n: facts.count,
        count: UiStrings.number(facts.count),
        app: facts.topApp,
        memory: memory(facts.topMemory),
      );

  /// "6,5 GB", "659 MB". A leading ≈ marks an estimated number.
  static String memory(int bytes, {bool approximate = false}) =>
      '${approximate ? '≈' : ''}${UiStrings.bytes(bytes)}';

  /// Times in columns: "3h21", "52p", "0p".
  static String shortTime(Duration time) => UiStrings.durationShortOrZero(time);
}
