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
