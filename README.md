# jk_bottom_navigation

A native, floating **"lens" tab bar** for Flutter, in the style of Telegram for iOS. You can tap a tab, or press and drag a glass lens across the tabs.

- **iOS**: SwiftUI in a `UiKitView`. iOS 26 uses Liquid Glass; iOS 15–25 use `.ultraThinMaterial`.
- **Android**: Jetpack Compose (Material 3) in an `AndroidView`. With Impeller, the bar is frosted and the lens refracts the Flutter content behind it.
- **Other platforms**: Flutter's `NavigationBar`.

| | iOS 26 | Android |
|---|---|---|
| At rest | <img src="screenshots/ios_1_normal.png" width="260"> | <img src="screenshots/android_1_normal.png" width="260"> |
| Held and dragged between two tabs | <img src="screenshots/ios_2_drag.png" width="260"> | <img src="screenshots/android_2_drag.png" width="260"> |
| Dark mode, held | <img src="screenshots/ios_3_dark.png" width="260"> | <img src="screenshots/android_3_dark.png" width="260"> |

## Features

- **Tap**: the lens glides to the tab as glass, lands as the selection pill, and `onTap` fires.
- **Press**: the glass lens appears as soon as your finger lands, a little larger than a tab and taller than the bar, and the bar swells with a bounce.
- **Drag**:
  - The lens follows your finger and stays inside the bar.
  - Icons and labels magnify inside it.
  - Crossing into a new tab gives a haptic and calls `onPreview`. With `changePageWhileDragging: true`, `onTap` also fires straight away.
- **Release**: the lens springs to the centre of the tab, and `onTap` fires.
- **Glass look while the lens is up**:

  | Effect | iOS | Android |
  |---|---|---|
  | Accent colour only where an icon or label is *inside* the lens | ✓ | ✓ |
  | Thin rim highlight with an orange / cyan prism glint | ✓ | ✓ |
  | Chromatic dispersion where icons cross the rim | ✓ (colour-shifted copies) | ✓ (shader) |
  | The bar's edges bend where the lens crosses them | ✓ | ✓ |
  | The Flutter content behind the lens is refracted | ✓ (Metal) | ✓ with Impeller (fragment shader) |
  | Glass bar | Liquid Glass on iOS 26+, material on 15–25 | Frosted with Impeller, opaque without |

- Numeric badges, an optional round search button, and an accent colour.
- **Accessibility**:
  - Every tab exposes its label, badge and selected state to VoiceOver and TalkBack.
  - Reduce Motion (iOS) or animator scale 0 (Android) tones down the lens effects. On iOS, Reduce Motion and Reduce Transparency also turn off refraction.
- Light and dark mode follow the app theme, or `brightness` if you set it.

## Installation

```yaml
dependencies:
  jk_bottom_navigation: ^1.0.6
```

You don't need to change `AppDelegate` or `MainActivity`. The platform view registers itself, and it works with both `FlutterActivity` and `FlutterFragmentActivity`.

### Requirements

| | Minimum |
|---|---|
| Flutter / Dart | 3.50.0 / 3.14.0 |
| iOS | 15.0. Swift Package Manager and CocoaPods are both supported. |
| Android | minSdk 24, **compileSdk 37.1+** (see below) |

The plugin uses Compose BOM `2026.12.00` (Compose UI 1.13), which requires the **app** to compile against API 37.1 or later. Flutter's default is 36, so set this in `android/app/build.gradle.kts`:

```kotlin
android {
    compileSdk {
        version = release(37) { minorApiLevel = 2 } // any 37.1+
    }
}
```

## Usage

```dart
import 'package:jk_bottom_navigation/jk_bottom_navigation.dart';

Scaffold(
  extendBody: true,
  body: IndexedStack(index: index, children: pages),
  bottomNavigationBar: SafeArea(
    minimum: const EdgeInsets.fromLTRB(16, 0, 16, 8),
    child: NativeTabBar(
      items: const [
        NativeTabItem(title: 'Chats', iosSymbol: 'bubble.left.fill', androidIcon: 'chat', badge: 3),
        NativeTabItem(title: 'Calls', iosSymbol: 'phone.fill', androidIcon: 'call'),
        NativeTabItem(title: 'Contacts', iosSymbol: 'person.crop.circle.fill', androidIcon: 'person'),
        NativeTabItem(title: 'Settings', iosSymbol: 'gearshape.fill', androidIcon: 'settings'),
      ],
      currentIndex: index,
      onTap: (i) => setState(() => index = i),
      onPreview: (i) => debugPrint('preview $i'),
      showSearchButton: true,
      onSearchTap: openSearch,
      accentColor: Colors.blue,
    ),
  ),
);
```

See [`example/`](example/lib/main.dart) for a complete demo, including a Settings page that toggles every option live.

## API

### `NativeTabBar`

| Parameter | Type | Default | Description |
|---|---|---|---|
| `items` | `List<NativeTabItem>` | required | 2–5 tabs |
| `currentIndex` | `int` | required | Selected tab |
| `onTap` | `ValueChanged<int>` | required | A tab was committed by a tap, or by releasing after a drag |
| `onPreview` | `ValueChanged<int>?` | `null` | The lens is being dragged over a tab |
| `changePageWhileDragging` | `bool` | `false` | Fire `onTap` as soon as the lens enters a tab |
| `showSearchButton` | `bool` | `false` | Round search button on the trailing side |
| `onSearchTap` | `VoidCallback?` | `null` | Search button tapped |
| `accentColor` | `Color?` | platform | Colour of the selected icon and lens tint |
| `lensColor` | `Color?` | accent tint | Fill of the lens, used with its own alpha |
| `textStyle` | `TextStyle?` | platform | Label style. Only `fontSize`, `fontWeight`, `fontStyle` (italic), `letterSpacing` and `fontFamily` are used; colour always comes from the bar. `fontFamily` must be a font installed on the platform (iOS family name; Android `sans-serif` / `serif` / `monospace` / `cursive` or a system font). Flutter asset fonts are not visible to the native views. |
| `brightness` | `Brightness?` | app theme | Light or dark look of the native bar. Defaults to `Theme.of(context).brightness`, so it follows `MaterialApp.themeMode`; without a `Theme` it follows the system. |
| `height` | `double` | `64` | Bar height. On iOS and Android the widget adds `kNativeTabBarLiftHeadroom` (10) above it for the lens lift. |

### `NativeTabItem`

| Field | Type | Description |
|---|---|---|
| `title` | `String` | Label, also used for accessibility. Keep it short (about 8–10 characters): a longer label shrinks to 80% and is then cut with `…` |
| `icon` | `NativeTabIcon?` | A Flutter-side icon drawn on both platforms: `NativeTabIcon.data(IconData)`, `.svgAsset(name)` or `.svgString(svg)`. Takes precedence over the two fields below. |
| `selectedIcon` | `NativeTabIcon?` | Active-state icon, drawn inside the lens (the selected tab, or whichever tab the held lens is over). `icon` is then the inactive icon. Defaults to `icon`. Requires `icon`. |
| `iosSymbol` | `String?` | SF Symbol name, e.g. `bubble.left.fill` (used when `icon` is `null`) |
| `androidIcon` | `String?` | One of `chat`, `call`, `person`, `settings`, `home`, `chart`, `search`, `notifications`, `wallet`, `star` (used when `icon` is `null`) |
| `badge` | `int?` | Numeric badge. `null` or `0` hides it; values above 99 show as `99+` |

### Custom icons (`IconData` / SVG)

```dart
NativeTabItem(title: 'Home', icon: NativeTabIcon.data(Icons.home));            // any icon font
NativeTabItem(title: 'Map',  icon: NativeTabIcon.svgAsset('assets/map.svg'));  // SVG asset
NativeTabItem(title: 'Me',   icon: NativeTabIcon.svgString('<svg …/>'));       // SVG markup
```

Give a `selectedIcon` for an active/inactive pair, for example outline vs filled: `NativeTabItem(title: 'Home', icon: NativeTabIcon.data(Icons.home_outlined), selectedIcon: NativeTabIcon.data(Icons.home))`. The active icon shows inside the lens, so it follows the lens while you drag.

Dart rasterises the icon to a PNG (24 pt × device pixel ratio) and sends it to the native bar, which draws it as a **template**: only the shape (alpha) is used and it is tinted with the bar's colours, so the lens recolours it like a built-in icon. Multi-colour artwork therefore shows as one colour. Icons are re-rasterised when the pixel ratio changes. SVG support comes from `flutter_svg`.

## How it works

Each bar is a platform view (`jk_bottom_navigation`). Each one has its own `MethodChannel('jk_bottom_navigation_<viewId>')`, which uses `StandardMessageCodec` and sends colours as ARGB ints.

| Direction | Method | Arguments |
|---|---|---|
| native → Dart | `onTap`, `onPreview` | `int` |
| native → Dart | `onSearchTap` | — |
| native → Dart | `onLens` (Android) | 9 doubles: bar rect, lens rect, hold progress |
| Dart → native | `setIndex` | `int` |
| Dart → native | `updateItems` | `List<Map>` (`title`, `iosSymbol`, `androidIcon`, `iconPng`, `selectedIconPng`, `badge`) |
| Dart → native | `setBadge` | `{index: int, value: int?}` |
| Dart → native | `setAccent` | `int?` |
| Dart → native | `setBrightness` | `bool` (dark) |
| Dart → native | `setBackdrop` (Android) | `bool`: Flutter draws the frost and refraction under the bar |
| Dart → native | `setLensColor` | `int?` |
| Dart → native | `setTextStyle` | `{fontSize, fontWeight, italic, letterSpacing, fontFamily}?` |
| Dart → native | `setOptions` | `{showSearchButton: bool, changePageWhileDragging: bool}` |

The lens formulas live in `LensPhysics.swift` and `LensPhysics.kt`, and both files are unit-tested. Refraction is drawn by `LensRefraction.swift` on iOS (a Metal shader compiled at runtime, so apps don't need the Metal Toolchain to build) and by `shaders/lens_refraction.frag` on Android.

## Known limitations

- **iOS refraction** reads the frame from Flutter's Metal layer, which is an engine implementation detail and not a public API. A future Flutter release can break it; the lens then falls back to a drawn highlight.
- **Android frost and refraction** are drawn by Flutter under the native bar and need Impeller (`ImageFilter.isShaderFilterSupported`). Without it the bar is 95% opaque and the lens is clear. The search button is always opaque.
- **Platform views behind the bar** (maps, web views) are not part of the Flutter frame, so they are not refracted.
- **No scroll minimise:** the bar doesn't shrink on scroll the way a native `UITabBar` does, because it can't observe Flutter scroll views.
- **Touches:** the native view extends past the bar (10 pt above, 20 pt on each side, 12 pt below) so the lens has room to draw. The 10 pt headroom is part of the widget and takes touches. The bar uses an `EagerGestureRecognizer`, so it claims every touch that starts inside its bounds.
- **Selection:** the native side selects a tab as soon as it is tapped. If `onTap` doesn't update `currentIndex`, the bar stays on the tapped tab until the next `setIndex`.

## Development

```sh
flutter test                                 # Dart widget/channel tests
cd example/android && ./gradlew :jk_bottom_navigation:testDebugUnitTest   # JUnit (LensPhysics)
cd example/ios && xcodebuild test -workspace Runner.xcworkspace -scheme Runner \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:RunnerTests  # Swift Testing
tool/ios_screenshots.sh <simulator-udid> light /tmp/shots   # drives the lens via XCUITest and captures frames
```

## License

MIT. See [LICENSE](LICENSE).
