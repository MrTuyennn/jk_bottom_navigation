## 1.1.0

* iOS: the bar is now the system `UITabBar` (Liquid Glass and its lens on iOS 26, the standard bar before that), based on `CNTabBar` from cupertino_native (BSD 3-Clause, see LICENSE). The plugin's own iOS lens and refraction are removed.
* Android: keeps the draggable glass lens. The lens now bends the frosted page, so the content under the bar can no longer be read through it.
* The bar is controlled on both platforms: if `onTap` does not change `currentIndex`, it goes back to it.
* `NativeTabBar.height` is now `double?`. On iOS, `null` uses the system bar's height, and the extra space around the bar is gone.
* `onPreview` and `changePageWhileDragging` only work on Android.
* `lensColor` on iOS is the selection indicator before iOS 26.
* Fix: the search button on iOS is a separate round bar, and tapping it keeps the selected tab.

## 1.0.6

* New glass lens on iOS and Android: appears on touch, follows the finger, glides between tabs.
* iOS: the lens refracts the content behind it.
* Android: frosted-glass bar and lens refraction (requires Impeller).
* Example: System / Light / Dark theme setting.

## 1.0.5

* Fix: the native bar now follows the app's theme (`MaterialApp.themeMode`) instead of only the system setting, on iOS and Android.
* `NativeTabBar.brightness`: forces a light or dark bar.

## 1.0.4

* `NativeTabBar.lensColor`: sets the fill of the lens.
* The inactive icon no longer shows through behind the selected one.
* Wider lens, a little wider than its tab, with padding at both bar ends.
* Narrower label margins, so five tabs keep one font size.

## 1.0.3

* The lens is wider on iOS and Android: its side margin inside each tab is now 1 instead of 4.

## 1.0.2

* Fix bug `…`.

## 1.0.1

* Custom icons: `NativeTabItem.icon` takes a `NativeTabIcon` built from an `IconData` (`NativeTabIcon.data`) or an SVG (`NativeTabIcon.svgAsset`, `NativeTabIcon.svgString`). Dart rasterises it and both platforms draw it as a tintable template, so the lens recolours it like a built-in icon.
* `NativeTabItem.selectedIcon`: an optional active-state icon, drawn inside the lens, with `icon` as the inactive one.
* `NativeTabBar.textStyle`: styles the tab labels (`fontSize`, `fontWeight`, `fontStyle`, `letterSpacing`, `fontFamily`; the colour stays with the bar).
* `iosSymbol` and `androidIcon` are now optional; one of `icon`, `iosSymbol` or `androidIcon` is required. Existing code keeps working.
* New dependency: `flutter_svg`.

## 1.0.0

First stable release.

* `NativeTabBar`: a floating "lens" tab bar rendered natively through platform views.
  * iOS: SwiftUI (Liquid Glass on iOS 26, `.ultraThinMaterial` from iOS 15).
  * Android: Jetpack Compose (Material 3), working under both `FlutterActivity` and `FlutterFragmentActivity`.
  * Other platforms: falls back to Flutter's `NavigationBar`.
* Tap gives a bouncy spring. Long-press (0.25 s) and drag moves the lens, which stretches with speed and magnifies the icon under it.
* Glass lens while held: rim highlight, accent colour only inside the lens, a 5 pt lift over the bar, chromatic dispersion at the rim. Android 13+ also gets AGSL refraction.
* `changePageWhileDragging`, `onPreview`, an optional round search button, numeric badges and an accent colour.
* Haptics, VoiceOver / TalkBack labels and selected state, and Reduce Motion support.
* Supports Swift Package Manager and CocoaPods.
