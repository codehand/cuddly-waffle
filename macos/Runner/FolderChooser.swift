import AppKit

/// The folder chooser of macOS, for the folders in which the Volume tab looks
/// for Unity projects. It only says which folder was chosen. Whether that
/// folder may be searched is decided in Dart, by `examineChoice` in
/// lib/services/volume_service.dart, which refuses the home folder itself,
/// whatever lies outside it and what macOS protects.
///
/// Free of Flutter, like BackgroundSampler, so that swiftc alone can check
/// it; BackgroundAppsChannel hands the answer to Dart.
enum FolderChooser {

  /// Shows the chooser as a sheet of `window`, or as a window of its own
  /// when there is none, and calls `completion` on the main thread with the
  /// path of the chosen folder, or with nil when it was called off.
  ///
  /// `message` stands above the list and `button` on the button that
  /// chooses, both in the language of the app. The other words of the panel
  /// are those of macOS.
  static func choose(
    message: String?, button: String?, in window: NSWindow?,
    completion: @escaping (String?) -> Void
  ) {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.allowsMultipleSelection = false
    // Only folders that are there: nothing is made on the way.
    panel.canCreateDirectories = false
    panel.resolvesAliases = true
    panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser
    if let message { panel.message = message }
    if let button { panel.prompt = button }

    let finish: (NSApplication.ModalResponse) -> Void = { response in
      completion(response == .OK ? panel.url?.path : nil)
    }
    if let window {
      panel.beginSheetModal(for: window, completionHandler: finish)
    } else {
      panel.begin(completionHandler: finish)
    }
  }
}
