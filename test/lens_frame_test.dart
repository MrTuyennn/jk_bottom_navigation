import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:jk_bottom_navigation/src/lens_backdrop.dart';

void main() {
  group('LensFrame.fromMessage', () {
    test('reads bar, lens and hold', () {
      final LensFrame frame = LensFrame.fromMessage(<double>[
        20, 10, 370, 64, 40, 6, 100, 72, 0.5,
      ])!;
      expect(frame.bar, const Rect.fromLTWH(20, 10, 370, 64));
      expect(frame.lens, const Rect.fromLTWH(40, 6, 100, 72));
      expect(frame.hold, 0.5);
    });

    test('clamps hold', () {
      expect(
        LensFrame.fromMessage(<double>[0, 0, 1, 1, 0, 0, 1, 1, 1.2])!.hold,
        1,
      );
      expect(
        LensFrame.fromMessage(<double>[0, 0, 1, 1, 0, 0, 1, 1, -0.1])!.hold,
        0,
      );
    });

    test('rejects anything that is not nine numbers', () {
      expect(LensFrame.fromMessage(null), isNull);
      expect(LensFrame.fromMessage(<double>[1, 2, 3]), isNull);
      expect(LensFrame.fromMessage('nope'), isNull);
    });
  });
}
