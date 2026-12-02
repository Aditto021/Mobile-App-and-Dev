/// MODULE: Smoothness tests — checks that keep 90/120 Hz phones smooth:
/// looping decorations repaint only themselves, list items don't animate
/// in while scrolling, cards don't tilt under a scrolling finger, and touch
/// resampling is on only for fast screens.
library;

import 'package:feriwala/core/services/display_performance_service.dart';
import 'package:feriwala/shared/widgets/motion_3d.dart';
import 'package:feriwala/shared/widgets/product_widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a spinning ring does not repaint the screen around it', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              Text('Static label'),
              Spin(
                child: SizedBox.square(
                  dimension: 40,
                  child: ColoredBox(color: Colors.purple),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    var labelPaints = 0;
    debugOnProfilePaint = (object) {
      if (object is RenderParagraph &&
          object.text.toPlainText() == 'Static label') {
        labelPaints++;
      }
    };
    try {
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 8));
      }
    } finally {
      debugOnProfilePaint = null;
    }
    expect(labelPaints, 0);
  });

  testWidgets('list items animate in when a screen opens, not while '
      'scrolling', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView.builder(
            controller: controller,
            itemCount: 60,
            itemBuilder: (_, i) =>
                SizedBox(height: 100, child: Text('item $i')).entrance(i),
          ),
        ),
      ),
    );
    Finder animated(String text) =>
        find.ancestor(of: find.text(text), matching: find.byType(Animate));
    expect(animated('item 0'), findsOneWidget);

    controller.jumpTo(4000);
    await tester.pump();
    expect(find.text('item 42'), findsOneWidget);
    expect(animated('item 42'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  group('product card tilt', () {
    Future<void> card(WidgetTester tester) => tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Tilt3D(
              child: SizedBox(width: 200, height: 260, child: Text('card')),
            ),
          ),
        ),
      ),
    );

    bool tilted(WidgetTester tester) {
      final t = tester.widget<Transform>(
        find
            .descendant(
              of: find.byType(Tilt3D),
              matching: find.byType(Transform),
            )
            .first,
      );
      return t.transform != Matrix4.identity();
    }

    Finder glare() => find.descendant(
      of: find.byType(Tilt3D),
      matching: find.byType(ClipRRect),
    );

    testWidgets('at rest it draws no glare layer', (tester) async {
      await card(tester);
      expect(tilted(tester), isFalse);
      expect(glare(), findsNothing);
    });

    testWidgets('a finger that scrolls does not tilt it', (tester) async {
      await card(tester);
      final g = await tester.startGesture(
        tester.getCenter(find.text('card')),
        kind: PointerDeviceKind.touch,
      );
      await g.moveBy(const Offset(0, -40));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tilted(tester), isFalse);
      await g.up();
      await tester.pump(const Duration(milliseconds: 500));
    });

    testWidgets('a press tilts it with a glare, and it settles after', (
      tester,
    ) async {
      await card(tester);
      final g = await tester.startGesture(
        tester.getCenter(find.text('card')) + const Offset(60, 60),
        kind: PointerDeviceKind.touch,
      );
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tilted(tester), isTrue);
      expect(glare(), findsOneWidget);
      await g.up();
      await tester.pumpAndSettle();
      expect(tilted(tester), isFalse);
      expect(glare(), findsNothing);
    });
  });

  test('touch resampling is on only for screens faster than 60 Hz', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final binding = GestureBinding.instance;
    final wasEnabled = binding.resamplingEnabled;
    final wasOffset = binding.samplingOffset;
    addTearDown(() {
      binding.resamplingEnabled = wasEnabled;
      binding.samplingOffset = wasOffset;
    });

    DisplayPerformance.useTouchResampling(120);
    expect(binding.resamplingEnabled, isTrue);
    expect(binding.samplingOffset, DisplayPerformance.samplingOffset);

    DisplayPerformance.useTouchResampling(60);
    expect(binding.resamplingEnabled, isFalse);
  });
}
