import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jk_bottom_navigation/jk_bottom_navigation.dart';

const List<NativeTabItem> _items = <NativeTabItem>[
  NativeTabItem(title: 'A', iosSymbol: 'a', androidIcon: 'chat'),
  NativeTabItem(title: 'B', iosSymbol: 'b', androidIcon: 'call', badge: 2),
  NativeTabItem(title: 'C', iosSymbol: 'c', androidIcon: 'person'),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final TestDefaultBinaryMessenger messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late int viewId;
  late Map<Object?, Object?> creationParams;
  late List<MethodCall> sent;

  setUp(() {
    sent = <MethodCall>[];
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
      }
      return null;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
  });

  MethodChannel channel() => MethodChannel('jk_bottom_navigation_$viewId');

  void captureOutgoing() {
    messenger.setMockMethodCallHandler(channel(), (MethodCall call) async {
      sent.add(call);
      return null;
    });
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
    bool showSearch = false,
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
          showSearchButton: showSearch,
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
    expect(
      tester.getSize(find.byType(NativeTabBar)).height,
      64 + kNativeTabBarLiftHeadroom,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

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
