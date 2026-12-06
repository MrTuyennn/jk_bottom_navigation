
import 'package:flutter/foundation.dart';

import 'native_tab_icon.dart';

/// One tab of a `NativeTabBar`.
@immutable
class NativeTabItem {
  /// Creates a tab item.
  const NativeTabItem({
    required this.title,
    this.icon,
    this.selectedIcon,
    this.iosSymbol,
    this.androidIcon,
    this.badge,
  }) : assert(
         icon != null || iosSymbol != null || androidIcon != null,
         'NativeTabItem needs an icon, an iosSymbol or an androidIcon',
       ),
       assert(
         selectedIcon == null || icon != null,
         'selectedIcon needs an icon (the inactive one)',
       );

  /// The label shown below the icon (also used for accessibility).
  final String title;

  /// A Flutter-side icon (an [IconData] or an SVG) drawn by the native bar on
  /// both platforms. When set it takes precedence over [iosSymbol] and
  /// [androidIcon], which then only serve as a fallback if rendering fails.
  final NativeTabIcon? icon;

  /// Optional icon for the active state, drawn inside the lens (i.e. on the
  /// selected tab, or on whichever tab the held lens is over). [icon] is the
  /// inactive icon, drawn everywhere else. Defaults to [icon]. Requires [icon].
  final NativeTabIcon? selectedIcon;

  /// SF Symbol name used on iOS, e.g. `bubble.left.fill`. Ignored when [icon]
  /// is set.
  final String? iosSymbol;

  /// Icon key used on Android. One of: `chat`, `call`, `person`, `settings`,
  /// `home`, `chart`, `search`, `notifications`, `wallet`, `star`. Ignored when
  /// [icon] is set.
  final String? androidIcon;

  /// Numeric badge shown on the icon. `null` or `0` hides it.
  final int? badge;

  /// Returns a copy with the given fields replaced. Pass
  /// [clearBadge] `true` to remove the badge.
  NativeTabItem copyWith({
    String? title,
    NativeTabIcon? icon,
    NativeTabIcon? selectedIcon,
    String? iosSymbol,
    String? androidIcon,
    int? badge,
    bool clearBadge = false,
  }) {
    return NativeTabItem(
      title: title ?? this.title,
      icon: icon ?? this.icon,
      selectedIcon: selectedIcon ?? this.selectedIcon,
      iosSymbol: iosSymbol ?? this.iosSymbol,
      androidIcon: androidIcon ?? this.androidIcon,
      badge: clearBadge ? null : (badge ?? this.badge),
    );
  }

  /// Serialises the item for the platform channel (StandardMessageCodec).
  ///
  /// [iconPng] and [selectedIconPng] are [icon] and [selectedIcon] rasterised by
  /// `NativeTabIcon.toPng`; the native side ignores them when `null` or empty.
  Map<String, Object?> toMap({
    Uint8List? iconPng,
    Uint8List? selectedIconPng,
  }) => <String, Object?>{
    'title': title,
    'iosSymbol': iosSymbol,
    'androidIcon': androidIcon,
    'iconPng': iconPng,
    'selectedIconPng': selectedIconPng,
    'badge': badge,
  };

  @override
  bool operator ==(Object other) =>
      other is NativeTabItem &&
      other.title == title &&
      other.icon == icon &&
      other.selectedIcon == selectedIcon &&
      other.iosSymbol == iosSymbol &&
      other.androidIcon == androidIcon &&
      other.badge == badge;

  @override
  int get hashCode => Object.hash(title, icon, selectedIcon, iosSymbol, androidIcon, badge);
}
