import '../i18n/strings.g.dart';
import 'background_strings.dart';
import 'docker_model.dart';
import 'headline.dart';
import 'rules_strings.dart';
import 'ui_strings.dart';
import 'volume_model.dart';

/// Text of the "Volume" tab. Sizes are always estimates — files shared by
/// hard links or clones free less than they measure — so the words around
/// them say "khoảng" and the numbers carry "≈".
abstract final class VolumeStrings {
  /// The name of the tab; the other tab keeps its own name.
  static String get tab => t.volume.tab;
  static String get tabsLabel => t.volume.tabsLabel;

  // Headline
  static List<HeadlinePart> headline(int clearableBytes) => HeadlinePart.of(
    t.volume.headline(size: size(clearableBytes, sign: false)),
  );
  static List<HeadlinePart> get firstMeasuring =>
      HeadlinePart.of(t.volume.firstMeasuring);
  static List<HeadlinePart> get unavailable =>
      HeadlinePart.of(t.volume.unavailable);

  /// Said once under the headline.
  static String get approximateMeaning => t.volume.approximateMeaning;
  static String measuredWhen(DateTime at) =>
      t.volume.measuredWhen(time: UiStrings.clock(at));
  static String get measuringNow => t.volume.measuringNow;
  static String get remeasure => t.volume.remeasure;

  // The one bar of the disk
  static String diskUsed(int bytes) =>
      t.volume.diskUsed(size: size(bytes, sign: false));
  static String diskClearable(int bytes) =>
      t.volume.diskClearable(size: size(bytes));
  static String diskFree(int bytes) =>
      t.volume.diskFree(size: size(bytes, sign: false));
  static String diskBarLabel({
    required int used,
    required int clearable,
    required int free,
  }) => t.volume.diskBarLabel(
    used: diskUsed(used),
    clearable: diskClearable(clearable),
    free: diskFree(free),
  );

  // Groups
  static String groupTitle(VolumeGroup group) => switch (group) {
    VolumeGroup.clearNow => t.volume.groupTitle.clearNow,
    VolumeGroup.reviewFirst => t.volume.groupTitle.reviewFirst,
    VolumeGroup.advice => t.volume.groupTitle.advice,
  };
  static String groupMeaning(VolumeGroup group) => switch (group) {
    VolumeGroup.clearNow => t.volume.groupMeaning.clearNow,
    VolumeGroup.reviewFirst => t.volume.groupMeaning.reviewFirst,
    VolumeGroup.advice => t.volume.groupMeaning.advice,
  };
  static String get emptyGroup => t.volume.emptyGroup;

  static String showMore(int entries, int bytes) => t.volume.showMore(
    n: entries,
    count: UiStrings.number(entries),
    size: size(bytes),
  );
  static String get showLess => t.volume.showLess;

  // Rows
  static String get clearButton => t.volume.clearButton;
  static String get openInFinder => t.volume.openInFinder;
  static String clearButtonLabel(String id) =>
      t.volume.clearButtonLabel(name: nameInSentence(id));
  static String openInFinderLabel(String id) =>
      t.volume.openInFinderLabel(name: nameInSentence(id));

  /// What a screen reader says of one row.
  static String rowLabel(
    String id,
    int bytes, {
    bool isUnreadable = false,
    bool isAsking = false,
  }) => isAsking
      ? t.volume.rowLabel(name: name(id), size: asking)
      : isUnreadable
      ? t.volume.rowLabel(name: name(id), size: unreadable)
      : bytes > 0
      ? t.volume.rowLabel(name: name(id), size: size(bytes))
      : name(id);

  /// Where the size would stand, for a folder that macOS keeps closed.
  static String get unreadable => t.volume.unreadable;

  /// Where the size would stand while macOS asks its owner whether the app
  /// may look into the folder, and waits for the answer.
  static String get asking => t.volume.asking;

  /// What macOS is asking and where its question may hide, for the folder
  /// in the container of another program.
  static String get askingMeaning => t.volume.askingMeaning;

  /// The same in the dialog, while a clearing waits for that answer.
  static String get askingNow => t.volume.askingNow;

  /// What the question of macOS itself says under its own words, when the
  /// app first looks into the cache of photo analysis. No view shows it:
  /// macOS reads it from `InfoPlist.strings` of the app, in the language of
  /// the Mac, before any of this code is asked. It stands here so that it
  /// is written and translated with the words of the tab it belongs to;
  /// test/ui/native_texts_test.dart holds those files to it.
  static String get askingReason => t.volume.askingReason;

  /// Why there is no size, and how the owner can change that, for the
  /// folder in the container of another program. macOS keeps a no for as
  /// long as the app runs and has no switch for this question alone; the
  /// one that opens the folder is named with what else it opens.
  static String get unreadableMeaning => t.volume.unreadableMeaning(
    button: remeasure,
    systemSettings: UiStrings.ofMac.systemSettings,
    privacyAndSecurity: UiStrings.ofMac.privacyAndSecurity,
    fullDiskAccess: UiStrings.ofMac.fullDiskAccess,
  );

  /// Why there is no size, for every other folder: it could not be read, and
  /// nothing is promised about how to change that.
  static String get unreadableFolder => t.volume.unreadableFolder;

  /// The name of an entry: what it is, not where it lies.
  static String name(String id) => t.volume.entryName[id] ?? id;

  /// The name as what is cleared or opened: "bộ nhớ đệm npm". Languages
  /// differ in what they change then: the first letter, the case, nothing.
  static String nameInSentence(String id) => t.volume.entryObject[id] ?? id;

  /// What happens once the entry is gone — in the opened row and again in
  /// the dialog, so nobody deletes on a guess.
  static String consequence(String id) => t.volume.consequence[id] ?? '';

  /// Where the entry lies, shown in the opened row with ~ for home. The few
  /// places outside the home folder stand there in full.
  static String place(VolumeEntry entry) {
    if (entry.isDocker) return t.volume.dockerPlace;
    return UiStrings.list([
      for (final path in entry.paths) '~/$path',
      if (entry.patternParent != null)
        '~/${entry.patternParent}/*${entry.patternSuffix}',
      // The folder the downloads lie in, or the build cache of Go. Which of
      // its folders are downloads is more than a pattern can say; the words
      // of Playwright's entry say it.
      if (entry.downloads case final downloads?) '~/${downloads.parent}',
      if (entry.nested case final nested?) '~/${nested.root}/${nested.shown}',
      if (entry.versions case final versions?) '~/${versions.folder}',
      ...?entry.outside?.roots,
    ]);
  }

  // The large folders of /private/tmp, which are only shown
  /// Above the list, with the size from which a folder is in it.
  static String get largeFolders =>
      t.volume.largeFolders(size: size(shownThreshold, sign: false));
  static String moreFolders(int folders, int bytes) => t.volume.moreFolders(
    n: folders,
    count: UiStrings.number(folders),
    size: size(bytes),
  );

  /// What a screen reader says of the button beside one folder.
  static String openFolderLabel(LargeFolder folder) =>
      t.volume.openInFinderLabel(name: folder.name);

  // The Library folders of Unity projects, one row per project
  /// What the row of a project is called; [name] is the end of its path.
  static String unityRow(String name) => t.volume.unityRow(name: name);

  /// What a screen reader says of that row, and of its button.
  static String unityRowLabel(
    String name,
    int bytes, {
    bool isUnreadable = false,
  }) => t.volume.rowLabel(
    name: unityRow(name),
    size: isUnreadable ? unreadable : size(bytes),
  );
  static String clearUnityLabel(String name) =>
      t.volume.clearButtonLabel(name: unityRow(name));

  /// A folder below the home folder, as the tab shows it.
  static String inHome(String relative) => '~/$relative';

  /// The one folder of [project] that is cleared.
  static String unityPlace(UnityProject project) => inHome(project.library);

  /// What the dialog asks: how much, in which folder, and what it costs.
  static String unityConfirmBody(UnityProject project) => UiStrings.sentences([
    t.volume.confirmBody(
      size: size(project.bytes, sign: false),
      place: unityPlace(project),
      trash: UiStrings.ofMac.trash,
    ),
    consequence(VolumeEntry.unityId),
  ]);

  /// Why nothing was cleared although no program holds the project: its
  /// lock file may belong to a Unity that still runs. [quietFor] is how long
  /// a lock has to stand before it counts as left behind.
  static String unityLocked(Duration quietFor) =>
      t.volume.unityLocked(time: UiStrings.durationWords(quietFor));

  // Where projects are looked for: the folders the owner chose
  /// The one line that offers to choose, before any folder was chosen.
  static String get unityOffer => t.volume.unityOffer;
  static String get chooseFolder => t.volume.chooseFolder;

  /// Above the chosen folders, with how far below them a project may lie.
  static String unityFolders(int depth) =>
      t.volume.unityFolders(n: depth, count: UiStrings.number(depth));
  static String get addFolder => t.volume.addFolder;
  static String get removeFolder => t.volume.removeFolder;
  static String removeFolderLabel(String folder) =>
      t.volume.removeFolderLabel(folder: inHome(folder));
  static String get unityNoneFound =>
      t.volume.unityNoneFound(size: size(shownThreshold, sign: false));
  static String folderTrouble(FolderTrouble trouble) => switch (trouble) {
    FolderTrouble.missing => t.volume.folderTrouble.missing,
    FolderTrouble.unreadable => t.volume.folderTrouble.unreadable,
    FolderTrouble.unsafe => t.volume.folderTrouble.unsafe,
  };
  static String folderRefused(FolderRefusal refusal) => switch (refusal) {
    FolderRefusal.home => t.volume.folderRefused.home,
    FolderRefusal.outside => t.volume.folderRefused.outside,
    FolderRefusal.protected => t.volume.folderRefused.protected(
      trash: UiStrings.ofMac.trash,
    ),
    FolderRefusal.unusable => t.volume.folderRefused.unusable,
    FolderRefusal.unreadable => t.volume.folderRefused.unreadable,
  };

  /// The words of this app in the folder chooser of macOS.
  static String get folderChooserMessage => t.volume.folderChooserMessage;
  static String get folderChooserButton => t.volume.folderChooserButton;

  // What only macOS can remove
  static String get openSystemSettings => RulesStrings.openSystemSettings;

  /// Instead of a size, where macOS does not let the app look into the
  /// folders of the models. That they are there does not say that the models
  /// still are, so this has to stay true after the switch was turned off.
  static String get appleIntelligenceUnmeasured =>
      t.volume.appleIntelligenceUnmeasured;

  /// Where the switch is and what stops working without it, with the names
  /// macOS itself gives them.
  static String get appleIntelligenceAdvice => t.volume.appleIntelligenceAdvice(
    systemSettings: UiStrings.ofMac.systemSettings,
    pane: UiStrings.ofMac.appleIntelligenceAndSiri,
    writingTools: UiStrings.ofMac.writingTools,
  );

  /// The button that puts this advice away, and what a screen reader says
  /// of it. The app cannot see whether Apple Intelligence was turned off,
  /// so its owner says when the advice has done its work.
  static String get appleIntelligenceHide => t.volume.appleIntelligenceHide;
  static String get appleIntelligenceHideLabel =>
      t.volume.appleIntelligenceHideLabel;

  /// The one line that stands for the hidden advice, and the button that
  /// brings it back.
  static String get appleIntelligenceHidden => t.volume.appleIntelligenceHidden;
  static String get appleIntelligenceShow => t.volume.appleIntelligenceShow;
  static String get appleIntelligenceShowLabel =>
      t.volume.appleIntelligenceShowLabel;

  // The Docker row
  /// What can be cleared, part by part. Null unless there are two: a single
  /// part would only repeat the number of the row.
  static String? dockerSummary(DockerUsage usage) =>
      usage.unusedImages > 0 && usage.buildCache > 0
      ? t.volume.dockerSummary(
          images: size(usage.unusedImages),
          cache: size(usage.buildCache),
        )
      : null;
  static String dockerVolumes(DockerUsage usage) => t.volume.dockerVolumes(
    n: usage.volumeCount,
    count: UiStrings.number(usage.volumeCount),
    size: size(usage.unusedVolumes),
  );

  /// The one safe button of the Docker row. It frees only images without a name
  /// and unused build cache, a part of what the row says beside it. So it has
  /// that size itself, and nobody reads it as clearing all of Docker.
  static String dockerPruneButton(DockerUsage usage) =>
      t.volume.dockerPruneButton(size: size(usage.prunable));
  static String dockerPruneButtonLabel(DockerUsage usage) =>
      t.volume.dockerPruneButtonLabel(size: size(usage.prunable));
  static String dockerPruneTitle({required bool isAsking}) =>
      isAsking ? t.volume.dockerPruneQuestion : t.volume.dockerPruneLabel;
  static String dockerPruneMeaning(DockerUsage usage) {
    final meaning = t.volume.dockerPruneMeaning;
    return switch ((usage.danglingImages > 0, usage.buildCache > 0)) {
      (true, true) => meaning.both,
      (true, false) => meaning.images,
      (false, _) => meaning.cache,
    }(button: dockerPruneButton(usage));
  }

  static String dockerConfirmBody(DockerUsage usage) {
    final body = t.volume.dockerConfirmBody;
    final images = size(usage.danglingImages);
    final cache = size(usage.buildCache);
    return switch ((usage.danglingImages > 0, usage.buildCache > 0)) {
      (true, true) => body.both(images: images, cache: cache),
      (true, false) => body.images(images: images),
      (false, _) => body.cache(cache: cache),
    };
  }

  // The images of the Docker row, one by one
  static String get images => t.volume.images;
  static String get deleteImage => t.volume.deleteImage;
  static String deleteImageLabel(DockerImage image) =>
      t.volume.deleteImageLabel(image: image.title);

  /// "tạo 3 tháng trước · không có tag · còn 2 tên khác"
  static String imageFacts(DockerImage image, DateTime now) => [
    imageAge(image.created, now),
    if (!image.hasTag) t.volume.imageWithoutTag,
    if (image.names.length > 1)
      t.volume.imageOtherNames(
        n: image.names.length - 1,
        count: UiStrings.number(image.names.length - 1),
      ),
  ].join(' · ');
  static String imageAge(DateTime? created, DateTime now) {
    if (created == null) return t.volume.createdUnknown;
    // Whole days of the calendar, whatever the time of day.
    final days = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(created.year, created.month, created.day)).inDays;
    final months = days ~/ 30.5;
    final years = days ~/ 365;
    return switch (days) {
      <= 0 => t.volume.createdToday,
      1 => t.volume.createdYesterday,
      < 31 => t.volume.createdDaysAgo(n: days, count: UiStrings.number(days)),
      < 365 => t.volume.createdMonthsAgo(
        n: months,
        count: UiStrings.number(months),
      ),
      _ => t.volume.createdYearsAgo(n: years, count: UiStrings.number(years)),
    };
  }

  static String moreImages(int images, int bytes) => t.volume.moreImages(
    n: images,
    count: UiStrings.number(images),
    size: size(bytes),
  );

  /// Why some images have no line of their own.
  static String smallImages(int images) =>
      t.volume.smallImages(n: images, count: UiStrings.number(images));

  // Its dialog
  static String imageDialogTitle({required bool isAsking}) =>
      isAsking ? t.volume.imageDialogQuestion : t.volume.imageDialogTitle;
  static String imageConfirmBody(DockerImage image) => UiStrings.sentences([
    if (image.names.length > 1)
      t.volume.imageHasNames(
        n: image.names.length,
        count: UiStrings.number(image.names.length),
      ),
    t.volume.imageConfirmBody(size: size(image.ownBytes, sign: false)),
  ]);
  static String get imageChecking => t.volume.imageChecking;
  static String get imageDeleting => t.volume.imageDeleting;
  static String imageInUse(List<String> containers) => t.volume.imageInUse(
    n: _oneOrMore(containers),
    containers: UiStrings.list(containers),
  );
  static String get imageChanged => t.volume.imageChanged;
  static String get imageRefused => t.volume.imageRefused;
  static String get imageSilent => t.volume.imageSilent;
  static String get imageFailed => t.volume.imageFailed;

  /// Said after a refusal that came between two names.
  static String imageNamesGone(List<String> names) => t.volume.imageNamesGone(
    n: _oneOrMore(names),
    names: UiStrings.list(names),
  );
  static String imageDeleted(int? freed) => switch (freed) {
    null => t.volume.imageDeletedUnknownSize,
    // Less than anybody would notice.
    < 1000 * 1000 => t.volume.imageDeletedNothingFreed,
    final bytes => t.volume.imageDeleted(size: size(bytes, sign: false)),
  };

  static String get dockerClearing => t.volume.dockerClearing;
  static String dockerFreed(int bytes) =>
      t.volume.dockerFreed(size: size(bytes, sign: false));
  static String get dockerFailed => t.volume.dockerFailed;

  // The dialog, step by step
  static String dialogTitle(String id, {required bool isAsking}) => isAsking
      ? t.volume.clearQuestion(name: nameInSentence(id))
      : clearButtonLabel(id);
  static String confirmBody(VolumeEntry entry, int bytes) =>
      UiStrings.sentences([
        t.volume.confirmBody(
          size: size(bytes, sign: false),
          place: place(entry),
          trash: UiStrings.ofMac.trash,
        ),
        consequence(entry.id),
      ]);
  static String get cancel => t.volume.cancel;
  static String get confirmClear => t.volume.confirmClear;

  static String get checking => t.volume.checking;
  static String inUse(List<String> programs) =>
      t.volume.inUse(n: _oneOrMore(programs), programs: _programs(programs));

  /// For sentences that have the names themselves instead of their number: "the
  /// container X", "the containers X, Y". Russian says 21 like 1, which is
  /// right beside the number only.
  static int _oneOrMore(List<String> names) => names.length == 1 ? 1 : 2;

  static String _programs(List<String> names) => UiStrings.list([
    for (final name in names)
      switch (pidOfUnnamed(name)) {
        null => name,
        final pid => t.volume.unnamedProgram(pid: pid),
      },
  ]);

  // Gradle's helpers run without a window, so nobody could close them.
  static String get gradleIdle => t.volume.gradleIdle;
  static String get later => t.volume.later;
  static String get stopGradle => t.volume.stopGradle;
  static String get gradleBuilding => t.volume.gradleBuilding;
  static String get gradleStopping => t.volume.gradleStopping;
  static String gradleStays(List<String> helpers) => t.volume.gradleStays(
    n: _oneOrMore(helpers),
    helpers: UiStrings.listWithAnd(helpers),
  );

  static String get checkFailed => t.volume.checkFailed;
  static String get unsafePath => t.volume.unsafePath;
  static String get unreadableNow => t.volume.unreadableNow;

  /// Why nothing of the entry [id] was cleared although its folder is as it
  /// should be: something lies in it, or may lie in it, that is no cache
  /// and that no download brings back. Each such entry says what that is.
  static String holdsData(String id) => t.volume.holdsData[id] ?? unsafePath;

  // The copies photo analysis leaves behind: nobody can close macOS, so
  // these say when to try again instead of what to close.
  static String get copiesBusy => t.volume.copiesBusy;
  static String copiesKept(int copies) =>
      t.volume.copiesKept(n: copies, count: UiStrings.number(copies));

  // The old versions of Claude Code: what keeps one is a session in some
  // terminal, which its owner can end.
  static String get versionsBusy => t.volume.versionsBusy;
  static String versionsKept(int versions) =>
      t.volume.versionsKept(n: versions, count: UiStrings.number(versions));
  static String get currentUnknown => t.volume.currentUnknown;

  static String clearing(int files, int bytes) => t.volume.clearing(
    n: files,
    count: UiStrings.number(files),
    size: size(bytes),
  );
  static String get stop => t.volume.stop;
  static String get close => t.volume.close;

  static String freed(int bytes) =>
      t.volume.freed(size: size(bytes, sign: false));
  static String clearedWithoutDf(int files, int bytes) =>
      t.volume.clearedWithoutDf(
        n: files,
        count: UiStrings.number(files),
        size: size(bytes),
      );
  static String stoppedAfter(int files, int bytes) => t.volume.stoppedAfter(
    n: files,
    count: UiStrings.number(files),
    size: size(bytes),
  );
  static String get stoppedBeforeAny => t.volume.stoppedBeforeAny;
  static String leftBehind(int entries, Set<String> reasons) =>
      t.volume.leftBehind(
        n: entries,
        count: UiStrings.number(entries),
        reasons: UiStrings.list([
          for (final reason in reasons)
            switch (reason) {
              'permission' => t.volume.leftReason.permission,
              'busy' => t.volume.leftReason.busy,
              'otherVolume' => t.volume.leftReason.otherVolume,
              'unsafe' => t.volume.leftReason.unsafe,
              _ => t.volume.leftReason.unknown,
            },
        ]),
      );

  static String skippedInUse(int packages, List<String> programs) =>
      t.volume.skippedInUse(
        n: packages,
        count: UiStrings.number(packages),
        programs: _programs(programs),
      );

  /// "≈6,5 GB": decimal units like Activity Monitor, with a leading ≈
  /// unless [sign] is false because the words around it already say
  /// "khoảng".
  static String size(int bytes, {bool sign = true}) =>
      BackgroundStrings.memory(bytes, approximate: sign);
}
