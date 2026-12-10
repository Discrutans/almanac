import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    self.minSize = NSSize(width: 960, height: 640)
    self.maxSize = NSSize(width: 1280, height: 800)
    self.setContentSize(NSSize(width: 1200, height: 720))

    RegisterGeneratedPlugins(registry: flutterViewController)

    let channel = FlutterMethodChannel(
      name: "com.discrutans.almanac/high_refresh_rate",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "enable" else {
        result(FlutterMethodNotImplemented)
        return
      }
      if #available(macOS 12.0, *) {
        result(Double(NSScreen.main?.maximumFramesPerSecond ?? 60))
      } else {
        result(60.0)
      }
    }

    super.awakeFromNib()
  }
}
