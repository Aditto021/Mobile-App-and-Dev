import 'package:feriwala/core/theme/app_theme.dart';
import 'package:feriwala/data/state/shop_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A const widget that reads a theme colour while building. Flutter does
/// not rebuild const widgets on its own, which is what [applyLightMode]
/// has to handle.
class _Probe extends StatelessWidget {
  const _Probe();

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: AppColors.bg, child: const SizedBox.square(dimension: 10));
}

void main() {
  tearDown(() => lightMode.value = true);

  test('light (logo colours) is the default and differs from dark', () {
    expect(lightMode.value, isTrue);
    final light = (AppColors.bg, AppColors.primary, AppColors.text);
    lightMode.value = false;
    final dark = (AppColors.bg, AppColors.primary, AppColors.text);
    expect(light, isNot(dark));
    // Dark keeps the original deep-space palette.
    expect(dark.$1, const Color(0xFF090812));
    expect(dark.$2, const Color(0xFF7955C7));
    // Light uses the logo: cream page, terracotta, dark ink text.
    expect(light.$1, const Color(0xFFF6EFE4));
    expect(light.$2, const Color(0xFFBA5328));
    expect(light.$3, const Color(0xFF1F2A24));
  });

  testWidgets('switching the look repaints even const widgets', (
    tester,
  ) async {
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: _Probe()),
    ));
    Color shown() =>
        tester.widget<ColoredBox>(find.byType(ColoredBox)).color;
    expect(shown(), const Color(0xFFF6EFE4));
    applyLightMode(false);
    await tester.pump();
    expect(shown(), const Color(0xFF090812));
    applyLightMode(true);
    await tester.pump();
    expect(shown(), const Color(0xFFF6EFE4));
  });

  test('the choice is saved and restored with the shopper settings', () async {
    SharedPreferences.setMockInitialValues({});
    final shop = Shop();
    await shop.load();
    expect(lightMode.value, isTrue);
    shop.setLightMode(false);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('lightMode'), isFalse);

    lightMode.value = true;
    SharedPreferences.setMockInitialValues({'lightMode': false});
    await Shop().load();
    expect(lightMode.value, isFalse);
  });
}
