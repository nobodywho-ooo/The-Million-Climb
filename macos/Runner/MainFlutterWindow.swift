import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  /// 30% bigger than Flutter's default 800x600, also used as the minimum.
  static let defaultContentSize = NSSize(width: 1040, height: 780)

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    self.contentMinSize = MainFlutterWindow.defaultContentSize
    self.setContentSize(MainFlutterWindow.defaultContentSize)
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
