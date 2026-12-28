import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    // The macOS counterpart of Android's FLAG_SECURE: keep the window out of
    // screen sharing and recordings.
    self.sharingType = .none

    // The app can ask again after the window is recreated.
    let channel = FlutterMethodChannel(
      name: "masar/screen_guard",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    channel.setMethodCallHandler { [weak self] call, result in
      if call.method == "protect" {
        self?.sharingType = .none
        result(true)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }

    super.awakeFromNib()
  }
}
