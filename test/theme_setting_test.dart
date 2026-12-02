import 'package:feriwala/core/theme/app_theme.dart';
import 'package:feriwala/data/state/shop_state.dart';
import 'package:feriwala/features/account/account_screen.dart';
import 'package:feriwala/features/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The light/dark choice lives in Account settings, not on Home.
void main() {
  tearDown(() => lightMode.value = false);

  Future<Shop> pumpScreen(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final shop = Shop();
    await tester.runAsync(shop.load);
    shop.signIn('Aditi Rahman', 'aditi@example.com');
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: shop,
        child: MaterialApp(home: Scaffold(body: page)),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    return shop;
  }

  Future<void> finish(WidgetTester tester, Shop shop) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 15));
    shop.dispose();
  }

  testWidgets('Home has no theme button', (tester) async {
    final shop = await pumpScreen(tester, const HomeScreen());
    expect(find.byKey(const Key('theme-toggle')), findsNothing);
    await finish(tester, shop);
  });

  testWidgets('the Dark mode switch in settings changes the look', (
    tester,
  ) async {
    final shop = await pumpScreen(tester, const AccountScreen());
    final toggle = find.byKey(const Key('theme-toggle'));
    await tester.scrollUntilVisible(
      toggle,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(toggle);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -150));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Dark mode'), findsOneWidget);
    // Opens in the space look, so Dark mode starts on.
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);

    await tester.tap(toggle);
    await tester.pump(const Duration(milliseconds: 300));
    expect(lightMode.value, isTrue);
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);

    await tester.tap(toggle);
    await tester.pump(const Duration(milliseconds: 300));
    expect(lightMode.value, isFalse);
    await finish(tester, shop);
  });
}
