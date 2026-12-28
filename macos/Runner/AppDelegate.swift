import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  var windowChannel: FlutterMethodChannel?

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  @IBAction func openAbout(_ sender: Any?) {
    windowChannel?.invokeMethod("openAbout", arguments: nil)
  }

  @IBAction func openSettings(_ sender: Any?) {
    windowChannel?.invokeMethod("openSettings", arguments: nil)
  }

  @IBAction func newChat(_ sender: Any?) {
    windowChannel?.invokeMethod("newChat", arguments: nil)
  }

  @IBAction func attachFile(_ sender: Any?) {
    windowChannel?.invokeMethod("attachFile", arguments: nil)
  }

  @IBAction func toggleSidebar(_ sender: Any?) {
    windowChannel?.invokeMethod("toggleSidebar", arguments: nil)
  }

  @IBAction func toggleActivityPanel(_ sender: Any?) {
    windowChannel?.invokeMethod("toggleActivityPanel", arguments: nil)
  }

  @IBAction func toggleThinking(_ sender: Any?) {
    windowChannel?.invokeMethod("toggleThinking", arguments: nil)
  }

  @IBAction func regenerateResponse(_ sender: Any?) {
    windowChannel?.invokeMethod("regenerate", arguments: nil)
  }

  @IBAction func deleteConversation(_ sender: Any?) {
    windowChannel?.invokeMethod("deleteConversation", arguments: nil)
  }

  @IBAction func zoomIn(_ sender: Any?) {
    windowChannel?.invokeMethod("zoomIn", arguments: nil)
  }

  @IBAction func zoomOut(_ sender: Any?) {
    windowChannel?.invokeMethod("zoomOut", arguments: nil)
  }

  @IBAction func resetZoom(_ sender: Any?) {
    windowChannel?.invokeMethod("resetZoom", arguments: nil)
  }

  @IBAction func openGitHub(_ sender: Any?) {
    windowChannel?.invokeMethod("openUrl", arguments: "https://github.com/ilyeshdz/Panda")
  }

  @IBAction func reportBug(_ sender: Any?) {
    windowChannel?.invokeMethod("openUrl", arguments: "https://github.com/ilyeshdz/Panda/issues/new")
  }

  @IBAction func openContributing(_ sender: Any?) {
    windowChannel?.invokeMethod("openUrl", arguments: "https://github.com/ilyeshdz/Panda/blob/main/CONTRIBUTING.md")
  }
}
