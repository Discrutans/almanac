import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let messenger = registrar(forPlugin: "AlmanacHighRefreshRate")?.messenger() {
      let channel = FlutterMethodChannel(
        name: "com.discrutans.almanac/high_refresh_rate",
        binaryMessenger: messenger
      )
      channel.setMethodCallHandler { call, result in
        guard call.method == "enable" else {
          result(FlutterMethodNotImplemented)
          return
        }
        if #available(iOS 10.3, *) {
          result(Double(UIScreen.main.maximumFramesPerSecond))
        } else {
          result(60.0)
        }
      }
    }
    if let messenger = registrar(forPlugin: "AlmanacOpenUrl")?.messenger() {
      let channel = FlutterMethodChannel(
        name: "com.discrutans.almanac/open_url",
        binaryMessenger: messenger
      )
      channel.setMethodCallHandler { call, result in
        guard call.method == "open",
              let urlString = call.arguments as? String,
              let url = URL(string: urlString)
        else {
          result(false)
          return
        }
        UIApplication.shared.open(url, options: [:], completionHandler: { opened in
          result(opened)
        })
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
