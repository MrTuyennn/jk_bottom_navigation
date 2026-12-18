# jk_bottom_navigation

A native, floating bottom tab bar for Flutter, with a glass lens you can press and drag across the tabs, like the iOS 26 tab bar.

- **iOS**: the system `UITabBar` in a `UiKitView`. iOS 26 draws Liquid Glass; iOS 15–25 draw the standard translucent tab bar.
- **Android**: Jetpack Compose (Material 3) in an `AndroidView`, with the same glass lens drawn by the plugin. With Impeller, the bar is frosted and the lens refracts the Flutter content behind it.
- **Other platforms**: Flutter's `NavigationBar`.

The iOS bar is based on `CNTabBar` from [cupertino_native](https://github.com/serverpod/cupertino_native) (BSD 3-Clause, see [LICENSE](LICENSE)).

| | iOS 26 | Android |
|---|---|---|
| At rest | <img src="screenshots/ios_1_normal.png" width="260"> | <img src="screenshots/android_1_normal.png" width="260"> |
| iOS: search button. Android: lens held and dragged | <img src="screenshots/ios_2_search.png" width="260"> | <img src="screenshots/android_2_drag.png" width="260"> |
| Dark mode | <img src="screenshots/ios_3_dark.png" width="260"> | <img src="screenshots/android_3_dark.png" width="260"> |

## Features

- **iOS**: the system `UITabBar`, so you get the system look and the iOS 26 lens (press and drag), selection animation, haptics, Dynamic Type and VoiceOver for free.
- **Android**: a lens drawn by the plugin:
  - **Tap**: the lens glides to the tab as glass, lands as the selection pill, and `onTap` fires.
  - **Press and drag**: the lens appears as soon as your finger lands, the bar swells, icons and labels magnify inside it, and crossing into a new tab gives a haptic and calls `onPreview`. With `changePageWhileDragging: true`, `onTap` also fires straight away.
  - **Release**: the lens springs to the centre of the tab, and `onTap` fires.
- **Controlled**: if `onTap` does not change `currentIndex` (for example a tab that needs a login), the bar goes back to `currentIndex`.
- Numeric badges, an optional round search button, an accent colour and a label `textStyle` on both platforms.
- Custom icons (`IconData` or SVG) with an active and an inactive state.
- Light and dark mode follow the app theme, or `brightness` if you set it.
- **Accessibility**: every tab exposes its label, badge and selected state to VoiceOver and TalkBack. Animator scale 0 on Android tones down the lens effects.

## Installation

```yaml
dependencies:
  jk_bottom_navigation: ^1.1.0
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
| `onPreview` | `ValueChanged<int>?` | `null` | The lens is being dragged over a tab. Android only: the iOS system bar reports the tab when the finger lifts |
| `changePageWhileDragging` | `bool` | `false` | Fire `onTap` as soon as the lens enters a tab. Android only |
| `showSearchButton` | `bool` | `false` | Round search button on the trailing side. On iOS it is a second tab bar with one item next to the main one |
| `onSearchTap` | `VoidCallback?` | `null` | Search button tapped |
| `accentColor` | `Color?` | platform | Colour of the selected icon and label |
| `lensColor` | `Color?` | accent tint | Fill of the lens, used with its own alpha, defaults to a light tint of the accent. On iOS it is the selection indicator before iOS 26 (iOS 26 draws its own glass) |
| `textStyle` | `TextStyle?` | platform | Label style. Only `fontSize`, `fontWeight`, `fontStyle` (italic), `letterSpacing` and `fontFamily` are used; colour always comes from the bar. `fontFamily` must be a font installed on the platform (iOS family name; Android `sans-serif` / `serif` / `monospace` / `cursive` or a system font). Flutter asset fonts are not visible to the native views. |
| `brightness` | `Brightness?` | app theme | Light or dark look of the native bar. Defaults to `Theme.of(context).brightness`, so it follows `MaterialApp.themeMode`; without a `Theme` it follows the system. |
| `height` | `double?` | `null` | Bar height. On iOS, `null` uses the height UIKit reports for the system bar. On Android and elsewhere `null` means 64, and on Android the widget adds `kNativeTabBarLiftHeadroom` (10) above it for the lens lift. |

### `NativeTabItem`

| Field | Type | Description |
|---|---|---|
| `title` | `String` | Label, also used for accessibility. Keep it short (about 8–10 characters): a longer label shrinks to 80% and is then cut with `…` |
| `icon` | `NativeTabIcon?` | A Flutter-side icon drawn on both platforms: `NativeTabIcon.data(IconData)`, `.svgAsset(name)` or `.svgString(svg)`. Takes precedence over the two fields below. |
| `selectedIcon` | `NativeTabIcon?` | Active-state icon (the selected tab; on Android also whichever tab the held lens is over). `icon` is then the inactive icon. Defaults to `icon`. Requires `icon`. |
| `iosSymbol` | `String?` | SF Symbol name, e.g. `bubble.left.fill` (used when `icon` is `null`) |
| `androidIcon` | `String?` | One of `chat`, `call`, `person`, `settings`, `home`, `chart`, `search`, `notifications`, `wallet`, `star` (used when `icon` is `null`) |
| `badge` | `int?` | Numeric badge. `null` or `0` hides it; values above 99 show as `99+` |

### Custom icons (`IconData` / SVG)

```dart
NativeTabItem(title: 'Home', icon: NativeTabIcon.data(Icons.home));            // any icon font
NativeTabItem(title: 'Map',  icon: NativeTabIcon.svgAsset('assets/map.svg'));  // SVG asset
NativeTabItem(title: 'Me',   icon: NativeTabIcon.svgString('<svg …/>'));       // SVG markup
```

Give a `selectedIcon` for an active/inactive pair, for example outline vs filled: `NativeTabItem(title: 'Home', icon: NativeTabIcon.data(Icons.home_outlined), selectedIcon: NativeTabIcon.data(Icons.home))`. 

Dart rasterises the icon to a PNG (24 pt × device pixel ratio) and sends it to the native bar, which draws it as a **template**: only the shape (alpha) is used and it is tinted with the bar's colours, so it is recoloured like a built-in icon. Multi-colour artwork therefore shows as one colour. Icons are re-rasterised when the pixel ratio changes. SVG support comes from `flutter_svg`.

## Placing the bar

Float it over the content, so the glass has something to show, and leave room at the bottom of your lists (`extendBody: true` and some bottom padding, as in Usage). With a text field on the page, set `resizeToAvoidBottomInset: false` on the `Scaffold` so the keyboard covers the bar instead of the bar riding above it. Changing the theme, accent, items or search button later updates the same native view; nothing is recreated.

On iOS the widget is exactly as tall as the system bar and has no extra space around it. Liquid Glass needs Xcode 26 or later to build and iOS 26 or later to run, and `UIDesignRequiresCompatibility` must not be `true` in `Info.plist`. A symbol that a given iOS version doesn't have is replaced by a circle, so an older system never shows an empty tab.

## How it works

Each bar is a platform view (`jk_bottom_navigation`). Each one has its own `MethodChannel('jk_bottom_navigation_<viewId>')`, which uses `StandardMessageCodec` and sends colours as ARGB ints.

| Direction | Method | Arguments |
|---|---|---|
| native → Dart | `onTap`, `onPreview` (Android) | `int` |
| native → Dart | `onSearchTap` | — |
| native → Dart | `onLens` (Android) | 9 doubles: bar rect, lens rect, hold progress |
| Dart → native | `getIntrinsicSize` (iOS) | returns `{width, height}` of the system bar |
| Dart → native | `setIndex` | `int` |
| Dart → native | `updateItems` | `List<Map>` (`title`, `iosSymbol`, `androidIcon`, `iconPng`, `selectedIconPng`, `badge`) |
| Dart → native | `setBadge` | `{index: int, value: int?}` |
| Dart → native | `setAccent` | `int?` |
| Dart → native | `setBrightness` | `bool` (dark) |
| Dart → native | `setBackdrop` (Android) | `bool`: Flutter draws the frost and refraction under the bar |
| Dart → native | `setLensColor` | `int?` |
| Dart → native | `setTextStyle` | `{fontSize, fontWeight, italic, letterSpacing, fontFamily}?` |
| Dart → native | `setOptions` | `{showSearchButton: bool, changePageWhileDragging: bool}` |

The Android lens formulas live in `LensPhysics.kt` (unit-tested), and its refraction is drawn by `android/shaders/lens_refraction.frag`.

## Known limitations

- **Android frost and refraction** are drawn by Flutter under the native bar and need Impeller (`ImageFilter.isShaderFilterSupported`). Without it the bar is 95% opaque and the lens is clear. The search button is always opaque.
- **iOS** uses the system bar, so it has no refraction shader and no `onPreview`; the lens is the one iOS 26 draws.
- **Platform views behind the bar** (maps, web views) are not part of the Flutter frame, so they are not refracted.
- **No scroll minimise:** the bar doesn't shrink on scroll the way a native `UITabBar` can, because it can't observe Flutter scroll views.
- **Touches:** on Android the native view extends past the bar (10 pt above, 20 pt on each side, 12 pt below) so the lens has room to draw, and the bar claims every touch that starts inside its bounds.
- **Label font:** `fontFamily` must be installed on the platform. Flutter asset fonts are not visible to the native views.

## Development

```sh
flutter test                                 # Dart widget/channel tests
cd example/android && ./gradlew :jk_bottom_navigation:testDebugUnitTest   # JUnit (LensPhysics)
cd example/ios && xcodebuild test -workspace Runner.xcworkspace -scheme Runner \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:RunnerTests  # Swift Testing
tool/ios_screenshots.sh <simulator-udid> light /tmp/shots   # drives the bar via XCUITest and captures frames
```

## License

MIT. See [LICENSE](LICENSE).
