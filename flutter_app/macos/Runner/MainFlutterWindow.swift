import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    var windowFrame = self.frame
    windowFrame.size = NSSize(width: 440, height: 880)
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerAutoBackupChannel(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }

  private func registerAutoBackupChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.careycarroll.fitness_trainer/auto_backup",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "pickBackupFolder":
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose Backup Folder"
        let handleResponse: (NSApplication.ModalResponse) -> Void = { response in
          guard response == .OK, let url = panel.url else {
            result(nil)
            return
          }
          do {
            let bookmark = try url.bookmarkData(
              options: .withSecurityScope,
              includingResourceValuesForKeys: nil,
              relativeTo: nil
            )
            result([
              "uri": bookmark.base64EncodedString(),
              "label": url.lastPathComponent
            ])
          } catch {
            result(FlutterError(code: "BOOKMARK_FAILED", message: error.localizedDescription, details: nil))
          }
        }
        if let window = self {
          panel.beginSheetModal(for: window, completionHandler: handleResponse)
        } else {
          handleResponse(panel.runModal())
        }

      case "writeBackupFile":
        guard let args = call.arguments as? [String: Any],
              let bookmarkB64 = args["treeUri"] as? String,
              let fileName = args["fileName"] as? String,
              let content = args["content"] as? String,
              let bookmarkData = Data(base64Encoded: bookmarkB64) else {
          result(FlutterError(code: "INVALID_ARGS", message: "Missing arguments", details: nil))
          return
        }
        do {
          var isStale = false
          let dirUrl = try URL(
            resolvingBookmarkData: bookmarkData,
            options: .withSecurityScope,
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
          )
          guard dirUrl.startAccessingSecurityScopedResource() else {
            result(FlutterError(code: "ACCESS_DENIED", message: "Cannot access backup folder", details: nil))
            return
          }
          defer { dirUrl.stopAccessingSecurityScopedResource() }
          let fileUrl = dirUrl.appendingPathComponent(fileName)
          try content.write(to: fileUrl, atomically: true, encoding: .utf8)
          result(true)
        } catch {
          result(FlutterError(code: "WRITE_FAILED", message: error.localizedDescription, details: nil))
        }

      case "pruneOldBackups":
        guard let args = call.arguments as? [String: Any],
              let bookmarkB64 = args["treeUri"] as? String,
              let keepCount = args["keepCount"] as? Int,
              let bookmarkData = Data(base64Encoded: bookmarkB64) else {
          result(0)
          return
        }
        let prefix = (args["prefix"] as? String) ?? "fitness_trainer_backup_"
        if keepCount <= 0 {
          result(0)
          return
        }
        do {
          var isStale = false
          let dirUrl = try URL(
            resolvingBookmarkData: bookmarkData,
            options: .withSecurityScope,
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
          )
          guard dirUrl.startAccessingSecurityScopedResource() else {
            result(0)
            return
          }
          defer { dirUrl.stopAccessingSecurityScopedResource() }
          let fm = FileManager.default
          let urls = try fm.contentsOfDirectory(at: dirUrl, includingPropertiesForKeys: nil)
          let matches = urls
            .filter { $0.lastPathComponent.hasPrefix(prefix) && $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
          var deleted = 0
          if matches.count > keepCount {
            for oldUrl in matches.suffix(from: keepCount) {
              try fm.removeItem(at: oldUrl)
              deleted += 1
            }
          }
          result(deleted)
        } catch {
          result(FlutterError(code: "PRUNE_FAILED", message: error.localizedDescription, details: nil))
        }

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
