/// MODULE: App theme — Design tokens for the two looks, light (the logo's
/// cream paper, terracotta, mustard and leaf green; the default) and dark
/// (violet deep space), plus Poppins/Hind Siliguri text styles, the Material
/// theme and the 3D page transition.
///
/// Contains: lightMode, applyLightMode, AppColors, AppTheme,
/// _SwipeEverywhere, _NebulaTransitions, Txt.
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Which look the app uses: false = dark (deep space), true = light (the
/// logo colours). The app always opens in the space look; the Dark mode
/// switch in Account settings changes it until the app is closed. Change it
/// with [applyLightMode] so every screen repaints at once.
final ValueNotifier<bool> lightMode = ValueNotifier(false);

/// Switches the look and rebuilds the whole app in the new colours.
///
/// [AppColors] are read while widgets build and paint, and many widgets
/// are `const` (Flutter skips rebuilding those), so after the switch every
/// element is marked to rebuild and every render object to repaint.
void applyLightMode(bool on) {
  if (lightMode.value == on) return;
  lightMode.value = on;
  final root = WidgetsBinding.instance.rootElement;
  if (root == null) return;
  void refresh(Element e) {
    e.markNeedsBuild();
    if (e is RenderObjectElement) e.renderObject.markNeedsPaint();
    e.visitChildren(refresh);
  }

  root.visitChildren(refresh);
}

/// Colour palette. Every colour has a light value (from the logo) and a
/// dark value (the original deep-space palette).
class AppColors {
  static bool get light => lightMode.value;
  static Color _pick(int light, int dark) => Color(AppColors.light ? light : dark);

  // Surfaces: page background, cards, raised panels (dialogs, menus).
  static Color get bg => _pick(0xFFF6EFE4, 0xFF090812);
  static Color get surface => _pick(0xFFFFFCF7, 0xFF100F1C);
  static Color get surfaceHigh => _pick(0xFFFFFFFF, 0xFF1B192B);

  /// Main brand colour: terracotta (the vendor's dhoti) / violet.
  static Color get primary => _pick(0xFFBA5328, 0xFF7955C7);
  static Color get primaryLight => _pick(0xFFC25A2A, 0xFFA78BFA);

  /// Accent colour for links and highlighted text on the page background.
  static Color get primaryText => _pick(0xFF94401C, 0xFFDDD6FE);

  /// Second accent: mustard (the basket and the sun) / magenta.
  static Color get secondary => _pick(0xFFB87514, 0xFFB16FAD);

  /// Third accent: leaf green / cyan, and a deeper shade of it.
  static Color get tertiary => _pick(0xFF5F8A36, 0xFF22D3EE);
  static Color get tertiaryDeep => _pick(0xFF41622A, 0xFF4F46E5);

  static Color get champagne => _pick(0xFF946512, 0xFFF3C98B);
  static Color get coral => _pick(0xFFD2553F, 0xFFFF7A75);
  static Color get gold => _pick(0xFFE0A526, 0xFFFBBF24);
  static Color get rose => _pick(0xFFC6424F, 0xFFFB7185);
  static Color get mint => _pick(0xFF2F8A4A, 0xFF34D399);

  // Text: the logo's dark green-black ink / near-white.
  static Color get text => _pick(0xFF1F2A24, 0xFFF5F3FF);
  static Color get textDim => _pick(0xFF4A544D, 0xFFCDD0DD);
  static Color get textFaint => _pick(0xFF6A7067, 0xFFA9AFC2);

  /// Icons and text drawn straight on a neutral or lightly tinted surface.
  static Color get fg => _pick(0xFF1F2A24, 0xFFFFFFFF);

  /// A neutral wash for track fills, dividers and soft borders: dark ink
  /// over the cream page, white over deep space.
  static Color veil(double alpha) => light
      ? const Color(0xFF5A3E2B).withValues(alpha: alpha * 0.75)
      : Colors.white.withValues(alpha: alpha);

  /// A recessed well (segmented controls and the like).
  static Color get sunken => light
      ? const Color(0xFF5A3E2B).withValues(alpha: 0.07)
      : Colors.black.withValues(alpha: 0.25);

  /// Soft tint for frosted panels (bottom bar, sheets).
  static Color get tintSoft => _pick(0xFFF2C9A8, 0xFFC4B5FD);

  static Color get glassFill => light
      ? Colors.white.withValues(alpha: 0.85)
      : Colors.white.withValues(alpha: 0.055);
  static Color get glassFillStrong => light
      ? Colors.white
      : Colors.white.withValues(alpha: 0.10);
  static Color get glassBorder => light
      ? const Color(0xFF8A6A50).withValues(alpha: 0.22)
      : const Color(0xFFB6C5FF).withValues(alpha: 0.17);

  /// Light catching the top edge of a card.
  static Color get rim => light
      ? const Color(0xFF8A6A50).withValues(alpha: 0.16)
      : Colors.white.withValues(alpha: 0.14);

  static LinearGradient get brandGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: light
        ? const [Color(0xFFB24E24), Color(0xFFD9733F)]
        : const [Color(0xFF7052B6), Color(0xFF9670C7)],
  );

  static LinearGradient get auroraGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: light
        ? const [
            Color(0xFFB24E24),
            Color(0xFFD9733F),
            Color(0xFFE0A526),
            Color(0xFF7FA04A),
          ]
        : const [
            Color(0xFF5663E9),
            Color(0xFF8B56E8),
            Color(0xFFD65CAB),
            Color(0xFFF3C98B),
          ],
  );

  static LinearGradient get textGradient => LinearGradient(
    colors: light
        ? const [Color(0xFF1F2A24), Color(0xFF8A3B19)]
        : const [Color(0xFFFFF7E9), Color(0xFFDDD6FE)],
  );
}

class AppTheme {
  static const fontFamily = 'Poppins';
  static const fallback = ['HindSiliguri'];

  /// Lets swipeable views (carousels, galleries, shelves) be dragged with a
  /// mouse too, so the web version swipes like the phone app.
  static const scrollBehavior = _SwipeEverywhere();

  /// Status and navigation bar icons that stay readable on either look.
  static SystemUiOverlayStyle get systemBars => SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: AppColors.light
        ? Brightness.dark
        : Brightness.light,
    statusBarBrightness: AppColors.light ? Brightness.light : Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: AppColors.light
        ? Brightness.dark
        : Brightness.light,
  );

  /// The "push back" half of the 3D page transition: while a new screen
  /// opens on top, this one sinks back and fades. Every route uses it, even
  /// ones with their own entrance (such as the splash → shell route).
  static Widget recede(
    BuildContext context,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context)) {
      return child;
    }
    final back = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      // Screens are transparent over the background, so the one underneath
      // fades as it recedes instead of showing through.
      opacity: Tween<double>(begin: 1, end: 0.12).animate(back),
      child: AnimatedBuilder(
        animation: back,
        child: child,
        builder: (context, child) => Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..scaleByDouble(1 - back.value * 0.07, 1 - back.value * 0.07, 1, 1),
          child: child,
        ),
      ),
    );
  }

  /// The Material theme for the current look ([lightMode]).
  static ThemeData get current {
    final light = AppColors.light;
    final scheme = light
        ? ColorScheme.light(
            primary: AppColors.primary,
            secondary: AppColors.secondary,
            surface: AppColors.surface,
            onSurface: AppColors.text,
            onPrimary: Colors.white,
          )
        : ColorScheme.dark(
            primary: AppColors.primary,
            secondary: AppColors.secondary,
            surface: AppColors.surface,
            onSurface: AppColors.text,
            onPrimary: Colors.white,
          );
    final base = ThemeData(
      useMaterial3: true,
      brightness: light ? Brightness.light : Brightness.dark,
      colorScheme: scheme,
      fontFamily: fontFamily,
      fontFamilyFallback: fallback,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: Colors.transparent,
      splashFactory: InkRipple.splashFactory,
      highlightColor: Colors.transparent,
    );
    return base.copyWith(
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surfaceHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: AppColors.glassBorder),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: AppColors.glassBorder,
        thickness: 1,
        space: 28,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primaryText,
          minimumSize: const Size(44, 44),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.primaryText,
      ),
      switchTheme: !light
          ? null
          : SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.veil(0.12),
        ),
      ),
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.text,
        displayColor: AppColors.text,
        fontFamily: fontFamily,
      ),
      iconTheme: IconThemeData(color: AppColors.text),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: systemBars,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.surfaceHigh.withValues(alpha: 0.97),
        contentTextStyle: TextStyle(
          color: AppColors.text,
          fontFamily: fontFamily,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: AppColors.glassBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.glassFill,
        hintStyle: TextStyle(color: AppColors.textFaint),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: AppColors.glassBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: AppColors.glassBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: AppColors.primaryLight, width: 1.4),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _NebulaTransitions(),
          TargetPlatform.iOS: _NebulaTransitions(),
          TargetPlatform.windows: _NebulaTransitions(),
          TargetPlatform.macOS: _NebulaTransitions(),
          TargetPlatform.linux: _NebulaTransitions(),
        },
      ),
    );
  }
}

class _SwipeEverywhere extends MaterialScrollBehavior {
  const _SwipeEverywhere();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.trackpad,
  };
}

/// 3D depth transition: the new screen swings forward out of the
/// background while the old one recedes behind it. Respects reduced motion.
class _NebulaTransitions extends PageTransitionsBuilder {
  const _NebulaTransitions();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 460);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context)) {
      return child;
    }
    final enter = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: enter,
      child: AnimatedBuilder(
        animation: enter,
        child: AppTheme.recede(context, secondaryAnimation, child),
        builder: (context, child) {
          final rise = 1 - enter.value;
          // Settled screens get a plain identity transform, so they add no
          // perspective to the 3D effects inside them.
          return Transform(
            alignment: Alignment.center,
            transform: rise == 0
                ? Matrix4.identity()
                : (Matrix4.identity()
                    ..setEntry(3, 2, 0.0012)
                    ..translateByDouble(0, rise * 36, 0, 1)
                    ..rotateX(rise * 0.14)
                    ..scaleByDouble(1 - rise * 0.05, 1 - rise * 0.05, 1, 1)),
            child: child,
          );
        },
      ),
    );
  }
}

class Txt {
  static const h1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 1.2,
    letterSpacing: -0.65,
  );
  static const h2 = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    height: 1.3,
  );
  static const h3 = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
  static const body = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );
  static const small = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.45,
  );
  static const bangla = TextStyle(
    fontFamily: 'HindSiliguri',
    fontWeight: FontWeight.w700,
  );
}
