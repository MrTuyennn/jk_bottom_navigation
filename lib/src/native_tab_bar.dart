import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'lens_backdrop.dart';
import 'native_tab_icon.dart';
import 'native_tab_item.dart';

/// The platform view type registered by the native side.
const String kNativeTabBarViewType = 'jk_bottom_navigation';

/// Android only: transparent space the native view keeps above the bar, so the held lens can lift
/// over the bar's top edge. On Android the widget is `height + kNativeTabBarLiftHeadroom` tall.
const double kNativeTabBarLiftHeadroom = 10;

// Android only: the native view reaches this far past the bar's sides and bottom, without taking
// layout space, so the held lens (taller and wider than the bar) and the bar's swell are not cut off.
const double _kSideRoom = 20;
const double _kBottomRoom = 12;

/// Prefix of the per-view method channel (`<prefix><viewId>`).
const String kNativeTabBarChannelPrefix = 'jk_bottom_navigation_';

/// A floating, native tab bar.
///
/// * iOS: the system `UITabBar`, so Liquid Glass on iOS 26 and the standard bar before that.
/// * Android: Jetpack Compose (Material 3) with a draggable glass lens, like the one the iOS 26
///   system bar has when you press and drag.
/// * Other platforms: Flutter's [NavigationBar].
///
/// Float it over the content, so the glass has something to show, and leave room at the bottom
/// of your lists. The widget is controlled: if [onTap] does not change [currentIndex] (for
/// example a tab that needs a login), the native bar goes back to [currentIndex].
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
    this.lensColor,
    this.textStyle,
    this.brightness,
    this.height,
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

  /// The lens is being dragged over a tab (not committed yet). Android only: on iOS the system bar
  /// draws its own lens and reports the tab when the finger lifts.
  final ValueChanged<int>? onPreview;

  /// When `true`, [onTap] fires as soon as the lens crosses into a new tab
  /// while dragging, instead of only on release. Android only.
  final bool changePageWhileDragging;

  /// Shows a separate round search button on the trailing side. On iOS it is a second tab bar
  /// with one item, next to the main one; on Android it is a round glass button.
  final bool showSearchButton;

  /// Called when the search button is tapped.
  final VoidCallback? onSearchTap;

  /// Tint of the selected tab / lens. Defaults to the platform accent.
  final Color? accentColor;

  /// Fill of the lens, used with its own alpha. Defaults to a light tint of [accentColor]. On iOS it
  /// is the selection indicator colour before iOS 26; iOS 26 draws its own glass.
  final Color? lensColor;

  /// Style of the tab labels. Only `fontSize`, `fontWeight`, `fontStyle`
  /// (italic), `letterSpacing` and `fontFamily` are used; unset fields keep the
  /// platform default. The colour always comes from the bar (base colour and
  /// [accentColor]).
  ///
  /// [TextStyle.fontFamily] must name a font installed on the platform (iOS:
  /// a font family / PostScript name; Android: `sans-serif`, `serif`,
  /// `monospace`, `cursive` or a system font). Fonts bundled as Flutter assets
  /// are not visible to the native views.
  final TextStyle? textStyle;

  /// Light or dark look of the native bar (iOS and Android).
  ///
  /// Defaults to the app's theme, `Theme.of(context).brightness`, so the bar
  /// follows `MaterialApp.themeMode`. Without a [Theme] above the bar it follows
  /// the system setting.
  final Brightness? brightness;

  /// Height of the bar. On iOS, `null` uses the height UIKit reports for the system bar (64 until
  /// it is known). On Android and elsewhere, `null` means 64, and on Android the widget adds
  /// [kNativeTabBarLiftHeadroom] of transparent space above it for the lens lift.
  final double? height;

  @override
  State<NativeTabBar> createState() => _NativeTabBarState();
}

class _NativeTabBarState extends State<NativeTabBar> {
  MethodChannel? _channel;

  /// The tab the native bar shows. It differs from `widget.currentIndex` right after a tap that
  /// the app did not accept.
  late int _nativeIndex = widget.currentIndex;

  /// iOS: the height UIKit reports for the system tab bar.
  double? _intrinsicHeight;

  /// Android: where the bar and the lens are, as reported by the native view.
  final ValueNotifier<LensFrame?> _lensFrame = ValueNotifier<LensFrame?>(null);

  /// Android: set once the page behind the bar can be frosted and refracted.
  ui.FragmentProgram? _lensProgram;
  final bool _backdropSupported =
      defaultTargetPlatform == TargetPlatform.android &&
      ui.ImageFilter.isShaderFilterSupported;

  @override
  void initState() {
    super.initState();
    if (_backdropSupported) _loadLensProgram();
  }

  Future<void> _loadLensProgram() async {
    try {
      final ui.FragmentProgram program = await loadLensProgram();
      if (mounted) setState(() => _lensProgram = program);
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'jk_bottom_navigation',
          context: ErrorDescription('while loading the lens shader'),
        ),
      );
      // The native bar was made translucent for the backdrop; put it back.
      _backdropFailed = true;
      _channel?.invokeMethod<void>('setBackdrop', false);
    }
  }

  bool _backdropFailed = false;

  /// Rasterised custom icons, sent to the native side as template PNGs.
  /// An empty entry marks an icon that failed to render (native falls back to
  /// the symbol / key).
  final Map<NativeTabIcon, Uint8List> _iconPng = <NativeTabIcon, Uint8List>{};
  double _pixelRatio = 0;

  /// Effective brightness, as last resolved for the native side.
  bool _dark = false;

  /// Value the platform view was first created with.
  bool? _creationDark;

  static final Set<Factory<OneSequenceGestureRecognizer>> _gestureRecognizers =
      <Factory<OneSequenceGestureRecognizer>>{
        Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
      };

  /// The subset of [style] the native labels understand.
  static Map<String, Object?>? _textStyleMap(TextStyle? style) {
    if (style == null) return null;
    return <String, Object?>{
      'fontSize': style.fontSize,
      'fontWeight': style.fontWeight?.value,
      'italic': style.fontStyle == FontStyle.italic,
      'letterSpacing': style.letterSpacing,
      'fontFamily': style.fontFamily,
    };
  }

  /// Whether every custom icon of [widget.items] has been rasterised.
  bool get _iconsReady => widget.items.every(
    (NativeTabItem e) =>
        (e.icon == null || _iconPng.containsKey(e.icon)) &&
        (e.selectedIcon == null || _iconPng.containsKey(e.selectedIcon)),
  );

  List<Map<String, Object?>> get _itemMaps => widget.items
      .map(
        (NativeTabItem e) => e.toMap(
          iconPng: e.icon == null ? null : _iconPng[e.icon],
          selectedIconPng: e.selectedIcon == null
              ? null
              : _iconPng[e.selectedIcon],
        ),
      )
      .toList();

  /// Resolves [NativeTabBar.brightness] and tells the native side on change.
  void _syncBrightness() {
    // `Theme.of` also registers the dependency that re-runs this on a change.
    final Brightness theme = Theme.of(context).brightness;
    final bool hasTheme =
        context.findAncestorWidgetOfExactType<Theme>() != null;
    final Brightness brightness =
        widget.brightness ??
        (hasTheme
            ? theme
            : MediaQuery.maybePlatformBrightnessOf(context) ??
                  Brightness.light);
    final bool dark = brightness == Brightness.dark;
    if (dark == _dark) return;
    _dark = dark;
    _channel?.invokeMethod<void>('setBrightness', dark);
  }

  Map<String, Object?> get _creationParams => <String, Object?>{
    'dark': _creationDark ??= _dark,
    'backdrop': _backdropSupported && !_backdropFailed,
    'items': _itemMaps,
    'index': widget.currentIndex,
    'accentColor': widget.accentColor?.toARGB32(),
    'lensColor': widget.lensColor?.toARGB32(),
    'textStyle': _textStyleMap(widget.textStyle),
    'showSearchButton': widget.showSearchButton,
    'changePageWhileDragging': widget.changePageWhileDragging,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncBrightness();
    final double ratio =
        MediaQuery.maybeDevicePixelRatioOf(context) ??
        View.maybeOf(context)?.devicePixelRatio ??
        1;
    if (ratio == _pixelRatio) return;
    final bool first = _pixelRatio == 0;
    _pixelRatio = ratio;
    // New density: re-rasterise everything (the old PNGs stay in use meanwhile).
    _syncIcons(all: !first);
  }

  /// Rasterises the custom icons that are missing (or all of them), then
  /// rebuilds / pushes the items to the native side.
  Future<void> _syncIcons({bool all = false}) async {
    final double ratio = _pixelRatio;
    final Set<NativeTabIcon> todo = <NativeTabIcon>{
      for (final NativeTabItem item in widget.items)
        for (final NativeTabIcon? icon in <NativeTabIcon?>[
          item.icon,
          item.selectedIcon,
        ])
          if (icon != null && (all || !_iconPng.containsKey(icon))) icon,
    };
    if (todo.isEmpty) return;
    final Map<NativeTabIcon, Uint8List> done = <NativeTabIcon, Uint8List>{};
    for (final NativeTabIcon icon in todo) {
      try {
        done[icon] = await icon.toPng(pixelRatio: ratio);
      } catch (error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'jk_bottom_navigation',
            context: ErrorDescription('while rasterising $icon'),
          ),
        );
        done[icon] = Uint8List(0);
      }
    }
    // A newer density or widget superseded this run.
    if (!mounted || ratio != _pixelRatio) return;
    setState(() => _iconPng.addAll(done));
    _pushItems();
  }

  /// Sends the full item list once all custom icons are ready.
  void _pushItems() {
    if (_channel == null || !_iconsReady) return;
    _channel!.invokeMethod<void>('updateItems', _itemMaps);
  }

  void _onPlatformViewCreated(int id) {
    final MethodChannel channel = MethodChannel(
      '$kNativeTabBarChannelPrefix$id',
    );
    channel.setMethodCallHandler(_handleCall);
    _channel = channel;
    // The theme may have changed while the view was being created.
    if (_creationDark != _dark) {
      channel.invokeMethod<void>('setBrightness', _dark);
    }
    if (_backdropFailed) channel.invokeMethod<void>('setBackdrop', false);
    if (widget.currentIndex != _nativeIndex) _reconcileIndex();
    if (defaultTargetPlatform == TargetPlatform.iOS) _requestIntrinsicHeight();
  }

  /// iOS: asks UIKit how tall the system tab bar wants to be.
  Future<void> _requestIntrinsicHeight() async {
    final MethodChannel? channel = _channel;
    if (channel == null || widget.height != null) return;
    try {
      final Map<Object?, Object?>? size = await channel
          .invokeMethod<Map<Object?, Object?>>('getIntrinsicSize');
      final double? h = (size?['height'] as num?)?.toDouble();
      if (!mounted || _channel != channel || h == null || h <= 0) return;
      if (h != _intrinsicHeight) setState(() => _intrinsicHeight = h);
    } on PlatformException catch (error) {
      debugPrint('NativeTabBar.getIntrinsicSize failed: $error');
    } on MissingPluginException {
      // No native view behind this channel (tests).
    }
  }

  /// Puts the native bar back on `widget.currentIndex` when it shows another tab.
  void _reconcileIndex() {
    if (_channel == null || _nativeIndex == widget.currentIndex) return;
    _nativeIndex = widget.currentIndex;
    _channel!.invokeMethod<void>('setIndex', widget.currentIndex);
  }

  Future<Object?> _handleCall(MethodCall call) async {
    if (!mounted) return null;
    switch (call.method) {
      case 'onTap':
        final int index = call.arguments as int;
        _nativeIndex = index;
        widget.onTap(index);
        // If onTap kept `currentIndex`, the native bar still shows the tapped tab: put it back
        // once the frame that carries the app's answer is done.
        SchedulerBinding.instance
          ..addPostFrameCallback((_) {
            if (mounted) _reconcileIndex();
          })
          ..scheduleFrame();
      case 'onPreview':
        widget.onPreview?.call(call.arguments as int);
      case 'onSearchTap':
        widget.onSearchTap?.call();
      case 'onLens':
        _lensFrame.value = LensFrame.fromMessage(call.arguments);
      default:
        throw MissingPluginException('Unknown method ${call.method}');
    }
    return null;
  }

  @override
  void didUpdateWidget(NativeTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncBrightness();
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
      } else if (_iconsReady) {
        _pushItems();
      } else {
        // New custom icons: rasterise first, `_syncIcons` pushes the items.
        _syncIcons();
      }
    }
    _reconcileIndex();
    if (oldWidget.accentColor != widget.accentColor) {
      channel.invokeMethod<void>('setAccent', widget.accentColor?.toARGB32());
    }
    if (oldWidget.lensColor != widget.lensColor) {
      channel.invokeMethod<void>('setLensColor', widget.lensColor?.toARGB32());
    }
    if (oldWidget.textStyle != widget.textStyle) {
      channel.invokeMethod<void>(
        'setTextStyle',
        _textStyleMap(widget.textStyle),
      );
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
    _lensFrame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool native =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android;
    // Custom icons are rasterised before the platform view is created, so its
    // creation params already carry them (a one-frame wait on first build).
    final Widget child = native && !_iconsReady
        ? const SizedBox.shrink()
        : switch (defaultTargetPlatform) {
            TargetPlatform.iOS => UiKitView(
              viewType: kNativeTabBarViewType,
              creationParams: _creationParams,
              creationParamsCodec: const StandardMessageCodec(),
              gestureRecognizers: _gestureRecognizers,
              onPlatformViewCreated: _onPlatformViewCreated,
            ),
            TargetPlatform.android => Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Positioned(
                  left: -_kSideRoom,
                  right: -_kSideRoom,
                  top: 0,
                  bottom: -_kBottomRoom,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      // Below the platform view: it filters the page, not the bar.
                      if (_lensProgram case final ui.FragmentProgram program)
                        LensBackdrop(
                          key: const ValueKey<String>('lens-backdrop'),
                          program: program,
                          frame: _lensFrame,
                        ),
                      AndroidView(
                        key: const ValueKey<String>('lens-view'),
                        viewType: kNativeTabBarViewType,
                        creationParams: _creationParams,
                        creationParamsCodec: const StandardMessageCodec(),
                        gestureRecognizers: _gestureRecognizers,
                        onPlatformViewCreated: _onPlatformViewCreated,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            _ => _FallbackNavigationBar(bar: widget),
          };
    final double height = switch (defaultTargetPlatform) {
      TargetPlatform.iOS => widget.height ?? _intrinsicHeight ?? 64,
      TargetPlatform.android =>
        (widget.height ?? 64) + kNativeTabBarLiftHeadroom,
      _ => widget.height ?? 64,
    };
    return SizedBox(height: height, child: child);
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
            height: bar.height ?? 64,
            selectedIndex: bar.currentIndex,
            indicatorColor:
                bar.lensColor ?? bar.accentColor?.withValues(alpha: 0.2),
            labelTextStyle: bar.textStyle == null
                ? null
                : WidgetStatePropertyAll<TextStyle>(bar.textStyle!),
            onDestinationSelected: bar.onTap,
            destinations: <Widget>[
              for (final NativeTabItem item in bar.items)
                NavigationDestination(
                  label: item.title,
                  selectedIcon: item.selectedIcon == null
                      ? null
                      : Builder(
                          builder: (BuildContext context) => item.selectedIcon!
                              .toWidget(color: IconTheme.of(context).color),
                        ),
                  icon: Badge.count(
                    count: item.badge ?? 0,
                    isLabelVisible: (item.badge ?? 0) > 0,
                    child: item.icon != null
                        ? Builder(
                            builder: (BuildContext context) => item.icon!
                                .toWidget(color: IconTheme.of(context).color),
                          )
                        : Icon(_icons[item.androidIcon] ?? Icons.circle),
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
