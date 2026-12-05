import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'native_tab_item.dart';

/// The platform view type registered by the native side.
const String kNativeTabBarViewType = 'jk_bottom_navigation';

/// Transparent space the native views keep above the bar, so the held lens can
/// lift over the bar's top edge. The widget is `height + kNativeTabBarLiftHeadroom` tall.
const double kNativeTabBarLiftHeadroom = 10;

/// Prefix of the per-view method channel (`<prefix><viewId>`).
const String kNativeTabBarChannelPrefix = 'jk_bottom_navigation_';

/// A floating, native "lens" tab bar.
///
/// * iOS: SwiftUI (Liquid Glass on iOS 26, material blur before that).
/// * Android: Jetpack Compose (Material 3).
/// * Other platforms: Flutter's [NavigationBar].
class NativeTabBar extends StatefulWidget {
  /// Creates a native tab bar.
  const NativeTabBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.onPreview,
    this.changePageWhileDragging = false,
    this.showSearchButton = false,
    this.onSearchTap,
    this.accentColor,
    this.height = 64,
  }) : assert(
         items.length >= 2 && items.length <= 5,
         'NativeTabBar needs between 2 and 5 items',
       ),
       assert(
         currentIndex >= 0 && currentIndex < items.length,
         'currentIndex out of range',
       );

  /// Tabs to show (2..5).
  final List<NativeTabItem> items;

  /// Selected tab.
  final int currentIndex;

  /// A tab was committed: tapped, or released after dragging the lens.
  final ValueChanged<int> onTap;

  /// The lens is being dragged over a tab (not committed yet).
  final ValueChanged<int>? onPreview;

  /// When `true`, [onTap] fires as soon as the lens crosses into a new tab
  /// while dragging, instead of only on release.
  final bool changePageWhileDragging;

  /// Shows a separate round search button on the trailing side.
  final bool showSearchButton;

  /// Called when the search button is tapped.
  final VoidCallback? onSearchTap;

  /// Tint of the selected tab / lens. Defaults to the platform accent.
  final Color? accentColor;

  /// Height of the bar. On iOS / Android the widget adds
  /// [kNativeTabBarLiftHeadroom] of transparent space above it for the lens lift.
  final double height;

  @override
  State<NativeTabBar> createState() => _NativeTabBarState();
}

class _NativeTabBarState extends State<NativeTabBar> {
  MethodChannel? _channel;

  static final Set<Factory<OneSequenceGestureRecognizer>> _gestureRecognizers =
      <Factory<OneSequenceGestureRecognizer>>{
        Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
      };

  Map<String, Object?> get _creationParams => <String, Object?>{
    'items': widget.items.map((NativeTabItem e) => e.toMap()).toList(),
    'index': widget.currentIndex,
    'accentColor': widget.accentColor?.toARGB32(),
    'showSearchButton': widget.showSearchButton,
    'changePageWhileDragging': widget.changePageWhileDragging,
  };

  void _onPlatformViewCreated(int id) {
    final MethodChannel channel = MethodChannel(
      '$kNativeTabBarChannelPrefix$id',
    );
    channel.setMethodCallHandler(_handleCall);
    _channel = channel;
  }

  Future<Object?> _handleCall(MethodCall call) async {
    if (!mounted) return null;
    switch (call.method) {
      case 'onTap':
        widget.onTap(call.arguments as int);
      case 'onPreview':
        widget.onPreview?.call(call.arguments as int);
      case 'onSearchTap':
        widget.onSearchTap?.call();
      default:
        throw MissingPluginException('Unknown method ${call.method}');
    }
    return null;
  }

  @override
  void didUpdateWidget(NativeTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final MethodChannel? channel = _channel;
    if (channel == null) return;

    if (!listEquals(oldWidget.items, widget.items)) {
      final List<int>? badgeOnly = _badgeOnlyChanges(
        oldWidget.items,
        widget.items,
      );
      if (badgeOnly != null) {
        for (final int i in badgeOnly) {
          channel.invokeMethod<void>('setBadge', <String, Object?>{
            'index': i,
            'value': widget.items[i].badge,
          });
        }
      } else {
        channel.invokeMethod<void>(
          'updateItems',
          widget.items.map((NativeTabItem e) => e.toMap()).toList(),
        );
      }
    }
    if (oldWidget.currentIndex != widget.currentIndex) {
      channel.invokeMethod<void>('setIndex', widget.currentIndex);
    }
    if (oldWidget.accentColor != widget.accentColor) {
      channel.invokeMethod<void>('setAccent', widget.accentColor?.toARGB32());
    }
    if (oldWidget.showSearchButton != widget.showSearchButton ||
        oldWidget.changePageWhileDragging != widget.changePageWhileDragging) {
      channel.invokeMethod<void>('setOptions', <String, Object?>{
        'showSearchButton': widget.showSearchButton,
        'changePageWhileDragging': widget.changePageWhileDragging,
      });
    }
  }

  /// Indices whose badge changed, or `null` when anything else changed.
  static List<int>? _badgeOnlyChanges(
    List<NativeTabItem> a,
    List<NativeTabItem> b,
  ) {
    if (a.length != b.length) return null;
    final List<int> changed = <int>[];
    for (int i = 0; i < a.length; i++) {
      if (a[i] == b[i]) continue;
      if (a[i].copyWith(clearBadge: true) != b[i].copyWith(clearBadge: true)) {
        return null;
      }
      changed.add(i);
    }
    return changed;
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    _channel = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool native =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android;
    final Widget child = switch (defaultTargetPlatform) {
      TargetPlatform.iOS => UiKitView(
        viewType: kNativeTabBarViewType,
        creationParams: _creationParams,
        creationParamsCodec: const StandardMessageCodec(),
        gestureRecognizers: _gestureRecognizers,
        onPlatformViewCreated: _onPlatformViewCreated,
      ),
      TargetPlatform.android => AndroidView(
        viewType: kNativeTabBarViewType,
        creationParams: _creationParams,
        creationParamsCodec: const StandardMessageCodec(),
        gestureRecognizers: _gestureRecognizers,
        onPlatformViewCreated: _onPlatformViewCreated,
      ),
      _ => _FallbackNavigationBar(bar: widget),
    };
    return SizedBox(
      height: widget.height + (native ? kNativeTabBarLiftHeadroom : 0),
      child: child,
    );
  }
}

class _FallbackNavigationBar extends StatelessWidget {
  const _FallbackNavigationBar({required this.bar});

  final NativeTabBar bar;

  static const Map<String, IconData> _icons = <String, IconData>{
    'chat': Icons.chat_bubble,
    'call': Icons.call,
    'person': Icons.person,
    'settings': Icons.settings,
    'home': Icons.home,
    'chart': Icons.bar_chart,
    'search': Icons.search,
    'notifications': Icons.notifications,
    'wallet': Icons.account_balance_wallet,
    'star': Icons.star,
  };

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: NavigationBar(
            height: bar.height,
            selectedIndex: bar.currentIndex,
            indicatorColor: bar.accentColor?.withValues(alpha: 0.2),
            onDestinationSelected: bar.onTap,
            destinations: <Widget>[
              for (final NativeTabItem item in bar.items)
                NavigationDestination(
                  label: item.title,
                  icon: Badge.count(
                    count: item.badge ?? 0,
                    isLabelVisible: (item.badge ?? 0) > 0,
                    child: Icon(_icons[item.androidIcon] ?? Icons.circle),
                  ),
                ),
            ],
          ),
        ),
        if (bar.showSearchButton)
          IconButton.filledTonal(
            tooltip: 'Search',
            onPressed: bar.onSearchTap,
            icon: const Icon(Icons.search),
          ),
      ],
    );
  }
}
