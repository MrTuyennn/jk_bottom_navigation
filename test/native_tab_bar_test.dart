import 'package:material_ui/material_ui.dart' show Icons, Theme, ThemeData;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jk_bottom_navigation/jk_bottom_navigation.dart';

const List<NativeTabItem> _items = <NativeTabItem>[
  NativeTabItem(title: 'A', iosSymbol: 'a', androidIcon: 'chat'),
  NativeTabItem(title: 'B', iosSymbol: 'b', androidIcon: 'call', badge: 2),
  NativeTabItem(title: 'C', iosSymbol: 'c', androidIcon: 'person'),
];

class IconDataHolder {
  const IconDataHolder(this.icon);
  final NativeTabIcon icon;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final TestDefaultBinaryMessenger messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late int viewId;
  late Map<Object?, Object?> creationParams;
  late List<MethodCall> sent;
  double? intrinsicHeight;

  MethodChannel channel() => MethodChannel('jk_bottom_navigation_$viewId');

  setUp(() {
    sent = <MethodCall>[];
    intrinsicHeight = null;
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      MethodCall call,
    ) async {
      if (call.method == 'create') {
        final Map<Object?, Object?> args =
            call.arguments as Map<Object?, Object?>;
        viewId = args['id']! as int;
        creationParams = const StandardMessageCodec().decodeMessage(
          ByteData.sublistView(args['params']! as Uint8List),
        ) as Map<Object?, Object?>;
        // Answer getIntrinsicSize from the first frame, as the native view does.
        messenger.setMockMethodCallHandler(channel(), (MethodCall call) async {
          if (call.method != 'getIntrinsicSize') {
            sent.add(call);
            return null;
          }
          final double? h = intrinsicHeight;
          return h == null
              ? null
              : <String, Object?>{'width': 300.0, 'height': h};
        });
      }
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
  });

  void captureOutgoing() {
    sent.clear();
  }

  Future<void> nativeCalls(String method, [Object? args]) async {
    final ByteData data = const StandardMethodCodec().encodeMethodCall(
      MethodCall(method, args),
    );
    await messenger.handlePlatformMessage(channel().name, data, (_) {});
  }

  Widget host({
    List<NativeTabItem> items = _items,
    int index = 0,
    Color? accent,
    TextStyle? textStyle,
    bool showSearch = false,
    double? height,
    ValueChanged<int>? onTap,
    ValueChanged<int>? onPreview,
    VoidCallback? onSearchTap,
  }) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: NativeTabBar(
          items: items,
          currentIndex: index,
          accentColor: accent,
          textStyle: textStyle,
          showSearchButton: showSearch,
          height: height,
          onTap: onTap ?? (_) {},
          onPreview: onPreview,
          onSearchTap: onSearchTap,
        ),
      ),
    );
  }

  testWidgets('sends creation params', (WidgetTester tester) async {
    await tester.pumpWidget(host(index: 1, accent: const Color(0xFF112233)));
    expect(creationParams['index'], 1);
    expect(creationParams['accentColor'], 0xFF112233);
    expect(creationParams['showSearchButton'], false);
    expect(creationParams['changePageWhileDragging'], false);
    final List<Object?> items = creationParams['items']! as List<Object?>;
    expect(items, hasLength(3));
    expect((items[1]! as Map<Object?, Object?>)['badge'], 2);
    expect(find.byType(SizedBox), findsWidgets);
    // No headroom or side room on iOS: the system bar draws inside its own bounds.
    expect(tester.getSize(find.byType(NativeTabBar)).height, 64);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('iOS height follows the native intrinsic size unless given', (
    WidgetTester tester,
  ) async {
    intrinsicHeight = 83;
    await tester.pumpWidget(host());
    await tester.pump();
    expect(tester.getSize(find.byType(NativeTabBar)).height, 83);

    await tester.pumpWidget(host(height: 70));
    await tester.pump();
    expect(tester.getSize(find.byType(NativeTabBar)).height, 70);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a tap the app refuses puts the native bar back', (
    WidgetTester tester,
  ) async {
    final List<int> taps = <int>[];
    await tester.pumpWidget(host(index: 0, onTap: taps.add));
    captureOutgoing();

    await nativeCalls('onTap', 2); // the app keeps index 0
    await tester.pump();
    expect(taps, <int>[2]);
    expect(sent.single.method, 'setIndex');
    expect(sent.single.arguments, 0);

    // A tap the app accepts is not undone.
    sent.clear();
    await nativeCalls('onTap', 1);
    await tester.pumpWidget(host(index: 1, onTap: taps.add));
    await tester.pump();
    expect(sent, isEmpty);

    // Tapping the tab that is already shown sends nothing back.
    await nativeCalls('onTap', 1);
    await tester.pump();
    expect(sent, isEmpty);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Android: lens room around the bar and frost under it', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host(index: 1));
    expect(creationParams['index'], 1);
    expect(creationParams['changePageWhileDragging'], false);
    // The widget is the bar plus the headroom for the lifted lens.
    expect(
      tester.getSize(find.byType(NativeTabBar)).height,
      64 + kNativeTabBarLiftHeadroom,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('native callbacks reach Dart callbacks', (
    WidgetTester tester,
  ) async {
    final List<String> log = <String>[];
    await tester.pumpWidget(
      host(
        onTap: (int i) => log.add('tap $i'),
        onPreview: (int i) => log.add('preview $i'),
        onSearchTap: () => log.add('search'),
      ),
    );
    await nativeCalls('onPreview', 2);
    await nativeCalls('onTap', 2);
    await nativeCalls('onSearchTap');
    expect(log, <String>['preview 2', 'tap 2', 'search']);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('didUpdateWidget sends setIndex / updateItems / setAccent', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host());
    captureOutgoing();

    await tester.pumpWidget(host(index: 2));
    expect(sent.single.method, 'setIndex');
    expect(sent.single.arguments, 2);

    sent.clear();
    final List<NativeTabItem> renamed = <NativeTabItem>[
      _items[0].copyWith(title: 'Z'),
      _items[1],
      _items[2],
    ];
    await tester.pumpWidget(host(index: 2, items: renamed));
    expect(sent.single.method, 'updateItems');
    expect(
      ((sent.single.arguments as List<Object?>)[0]!
          as Map<Object?, Object?>)['title'],
      'Z',
    );

    sent.clear();
    await tester.pumpWidget(
      host(index: 2, items: renamed, accent: const Color(0xFFFF0000)),
    );
    expect(sent.single.method, 'setAccent');
    expect(sent.single.arguments, 0xFFFF0000);

    sent.clear();
    await tester.pumpWidget(
      host(
        index: 2,
        items: renamed,
        accent: const Color(0xFFFF0000),
        showSearch: true,
      ),
    );
    expect(sent.single.method, 'setOptions');
    expect(
      (sent.single.arguments as Map<Object?, Object?>)['showSearchButton'],
      true,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('textStyle subset is sent at creation and on change', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host());
    expect(creationParams['textStyle'], isNull);
    captureOutgoing();

    await tester.pumpWidget(
      host(
        textStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          fontStyle: FontStyle.italic,
          letterSpacing: 0.5,
          fontFamily: 'Menlo',
          color: Color(0xFFFF0000), // ignored: the bar owns the colour
        ),
      ),
    );
    expect(sent.single.method, 'setTextStyle');
    expect(sent.single.arguments, <String, Object?>{
      'fontSize': 12.0,
      'fontWeight': 700,
      'italic': true,
      'letterSpacing': 0.5,
      'fontFamily': 'Menlo',
    });

    sent.clear();
    await tester.pumpWidget(host());
    expect(sent.single.method, 'setTextStyle');
    expect(sent.single.arguments, isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('brightness follows the app theme unless given', (
    WidgetTester tester,
  ) async {
    Widget themed(Brightness theme, {Brightness? brightness}) => Theme(
      data: ThemeData(brightness: theme),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: NativeTabBar(
          items: _items,
          currentIndex: 0,
          brightness: brightness,
          onTap: (_) {},
        ),
      ),
    );

    await tester.pumpWidget(themed(Brightness.dark));
    expect(creationParams['dark'], true);
    captureOutgoing();

    await tester.pumpWidget(themed(Brightness.light));
    expect(sent.single.method, 'setBrightness');
    expect(sent.single.arguments, false);

    sent.clear();
    await tester.pumpWidget(
      themed(Brightness.light, brightness: Brightness.dark),
    );
    expect(sent.single.method, 'setBrightness');
    expect(sent.single.arguments, true);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('without a Theme the bar follows the system brightness', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(host());
    expect(creationParams['dark'], true);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('badge-only change sends setBadge', (WidgetTester tester) async {
    await tester.pumpWidget(host());
    captureOutgoing();
    final List<NativeTabItem> updated = <NativeTabItem>[
      _items[0].copyWith(badge: 7),
      _items[1].copyWith(clearBadge: true),
      _items[2],
    ];
    await tester.pumpWidget(host(items: updated));
    expect(sent.map((MethodCall c) => c.method), <String>[
      'setBadge',
      'setBadge',
    ]);
    expect(sent[0].arguments, <String, Object?>{'index': 0, 'value': 7});
    expect(sent[1].arguments, <String, Object?>{'index': 1, 'value': null});
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('no channel traffic when nothing changes', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(host());
    captureOutgoing();
    await tester.pumpWidget(host());
    expect(sent, isEmpty);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('dispose clears the handler', (WidgetTester tester) async {
    int taps = 0;
    await tester.pumpWidget(host(onTap: (_) => taps++));
    await nativeCalls('onTap', 1);
    expect(taps, 1);
    await tester.pumpWidget(const SizedBox());
    await nativeCalls('onTap', 2);
    expect(taps, 1);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  group('custom icons', () {
    const String svg =
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 12">'
        '<rect width="24" height="12" fill="#000"/></svg>';

    /// Icons rasterise asynchronously (SVG compiles in an isolate): wait in
    /// real time until [done].
    Future<void> untilRasterised(
      WidgetTester tester,
      bool Function() done,
    ) async {
      for (int i = 0; i < 100 && !done(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
    }

    // PNG signature.
    const List<int> pngMagic = <int>[0x89, 0x50, 0x4E, 0x47];

    testWidgets('IconData and SVG rasterise to square PNGs', (
      WidgetTester tester,
    ) async {
      await tester.runAsync(() async {
        for (final NativeTabIcon icon in <NativeTabIcon>[
          const NativeTabIcon.data(Icons.home),
          const NativeTabIcon.svgString(svg),
        ]) {
          final Uint8List png = await icon.toPng(size: 24, pixelRatio: 3);
          expect(png.sublist(0, 4), pngMagic);
          final ByteData d = ByteData.sublistView(png);
          expect(d.getUint32(16), 72, reason: 'width, px');
          expect(d.getUint32(20), 72, reason: 'height, px');
        }
      });
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    test('equality is by value', () {
      expect(
        const NativeTabIcon.data(Icons.home),
        const NativeTabIcon.data(Icons.home),
      );
      expect(
        const NativeTabIcon.data(Icons.home),
        isNot(const NativeTabIcon.data(Icons.star)),
      );
      expect(
        const NativeTabIcon.svgString(svg),
        const NativeTabIcon.svgString(svg),
      );
      expect(
        const NativeTabIcon.svgAsset('a.svg', package: 'p'),
        const NativeTabIcon.svgAsset('a.svg', package: 'p'),
      );
    });

    test('selectedIcon needs an icon', () {
      expect(
        () => NativeTabItem(
          title: 'x',
          iosSymbol: 'a',
          selectedIcon: const NativeTabIcon.data(Icons.home),
        ),
        throwsAssertionError,
      );
    });

    test('item needs some icon', () {
      expect(() => NativeTabItem(title: 'x'), throwsAssertionError);
      expect(
        const NativeTabItem(title: 'x', icon: NativeTabIcon.data(Icons.home)),
        isNotNull,
      );
    });

    testWidgets('creation params carry iconPng; changing an icon re-sends it', (
      WidgetTester tester,
    ) async {
      List<NativeTabItem> items(IconDataHolder first) => <NativeTabItem>[
        NativeTabItem(
          title: 'A',
          icon: first.icon,
          selectedIcon: const NativeTabIcon.svgString(svg),
        ),
        const NativeTabItem(title: 'B', icon: NativeTabIcon.svgString(svg)),
        _items[2],
      ];

      await tester.pumpWidget(
        host(
          items: items(const IconDataHolder(NativeTabIcon.data(Icons.home))),
        ),
      );
      // Nothing is created until the icons are rasterised.
      expect(find.byType(UiKitView), findsNothing);
      await untilRasterised(
        tester,
        () => find.byType(UiKitView).evaluate().isNotEmpty,
      );
      expect(find.byType(UiKitView), findsOneWidget);

      final List<Object?> sentItems = creationParams['items']! as List<Object?>;
      final Map<Object?, Object?> a = sentItems[0]! as Map<Object?, Object?>;
      final Map<Object?, Object?> c = sentItems[2]! as Map<Object?, Object?>;
      expect((a['iconPng']! as Uint8List).sublist(0, 4), pngMagic);
      expect((a['selectedIconPng']! as Uint8List).sublist(0, 4), pngMagic);
      expect(
        (sentItems[1]! as Map<Object?, Object?>)['selectedIconPng'],
        isNull,
      );
      expect(c['iconPng'], isNull);
      expect(c['androidIcon'], 'person');

      captureOutgoing();
      await tester.pumpWidget(
        host(
          items: items(const IconDataHolder(NativeTabIcon.data(Icons.star))),
        ),
      );
      expect(sent, isEmpty, reason: 'waits for the new icon to rasterise');
      await untilRasterised(tester, () => sent.isNotEmpty);
      expect(sent.single.method, 'updateItems');
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  test('assert on item count', () {
    expect(
      () => NativeTabBar(
        items: _items.sublist(0, 1),
        currentIndex: 0,
        onTap: (_) {},
      ),
      throwsAssertionError,
    );
  });
}
