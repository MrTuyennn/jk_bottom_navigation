import Flutter
import UIKit

/// Registers the `jk_bottom_navigation` platform view. No AppDelegate changes needed.
public class JkBottomNavigationPlugin: NSObject, FlutterPlugin {
  public static let viewType = "jk_bottom_navigation"

  public static func register(with registrar: FlutterPluginRegistrar) {
    let factory = NativeTabBarFactory(messenger: registrar.messenger())
    registrar.register(factory, withId: viewType)
  }
}
