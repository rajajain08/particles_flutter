import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    // A fixed stage, so results are comparable between runs.
    self.setContentSize(NSSize(width: 1280, height: 800))
    self.center()
    // macOS stops drawing a covered window; stay above the others so a run
    // is not spoiled by someone clicking elsewhere.
    self.level = .floating

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
