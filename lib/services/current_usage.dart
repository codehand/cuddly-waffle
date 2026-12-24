import '../models/app_usage.dart';
import 'macos_app_tracker.dart';
import 'storage_service.dart';

/// Everything recorded up to the present.
///
/// A session is stored when it ends. Until then only the tracker knows it, so
/// the stored records alone say nothing about the app in front.
class CurrentUsage {
  const CurrentUsage({required this.stored, required this.open});

  final List<AppUsage> stored;

  /// The session that is still open, in two parts when it began before
  /// midnight. Only for showing: it is stored by the tracker, and nothing
  /// else may write it or anything made from it.
  final List<AppUsage> open;

  Iterable<AppUsage> get all => stored.followedBy(open);

  static Future<CurrentUsage> read([MacOSAppTracker? tracker]) async {
    // First the open session, then the records. When it ends in between, it is
    // in both, and the stored one counts.
    final open = (tracker ?? MacOSAppTracker.instance).runningUsage;
    final stored = await StorageService.instance.getAppUsage();
    return CurrentUsage(
      stored: stored,
      open: [
        for (final part in open)
          if (!stored.any((record) => _isSame(record, part))) part,
      ],
    );
  }

  /// Stored times have whole milliseconds.
  static bool _isSame(AppUsage stored, AppUsage open) =>
      stored.appName == open.appName &&
      stored.startTime.millisecondsSinceEpoch ==
          open.startTime.millisecondsSinceEpoch;
}
