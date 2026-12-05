import 'package:flutter/foundation.dart';

/// One tab of a `NativeTabBar`.
@immutable
class NativeTabItem {
  /// Creates a tab item.
  const NativeTabItem({
    required this.title,
    required this.iosSymbol,
    required this.androidIcon,
    this.badge,
  });

  /// The label shown below the icon (also used for accessibility).
  final String title;

  /// SF Symbol name used on iOS, e.g. `bubble.left.fill`.
  final String iosSymbol;

  /// Icon key used on Android. One of: `chat`, `call`, `person`, `settings`,
  /// `home`, `chart`, `search`, `notifications`, `wallet`, `star`.
  final String androidIcon;

  /// Numeric badge shown on the icon. `null` or `0` hides it.
  final int? badge;

  /// Returns a copy with the given fields replaced. Pass
  /// [clearBadge] `true` to remove the badge.
  NativeTabItem copyWith({
    String? title,
    String? iosSymbol,
    String? androidIcon,
    int? badge,
    bool clearBadge = false,
  }) {
    return NativeTabItem(
      title: title ?? this.title,
      iosSymbol: iosSymbol ?? this.iosSymbol,
      androidIcon: androidIcon ?? this.androidIcon,
      badge: clearBadge ? null : (badge ?? this.badge),
    );
  }

  /// Serialises the item for the platform channel (StandardMessageCodec).
  Map<String, Object?> toMap() => <String, Object?>{
    'title': title,
    'iosSymbol': iosSymbol,
    'androidIcon': androidIcon,
    'badge': badge,
  };

  @override
  bool operator ==(Object other) =>
      other is NativeTabItem &&
      other.title == title &&
      other.iosSymbol == iosSymbol &&
      other.androidIcon == androidIcon &&
      other.badge == badge;

  @override
  int get hashCode => Object.hash(title, iosSymbol, androidIcon, badge);
}
