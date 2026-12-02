/// MODULE: Brand logo widgets — The gliding cycle vendor shown when the app
/// opens, the app logo (the feriwala with his basket on a cream tile, the
/// same picture as the launcher icon) and the word mark.
///
/// The logo art is cream with dark line work, so it sits on its own cream
/// tile on top of either theme. Logo images are made from
/// tool/brand/feriwala_logo.webp by tool/gen_icons_test.dart.
///
/// Contains: CycleVendorLogo, _CycleVendorLogoState, BrandMark, BrandWordmark.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/config/brand_config.dart';
import '../../core/theme/app_theme.dart';
import 'glass_widgets.dart';

/// The logo's paper colour.
const logoCream = Color(0xFFF9F5F0);

/// The FeriWala cycle vendor, gently gliding on the splash screen only.
class CycleVendorLogo extends StatefulWidget {
  final double width;
  final double height;
  final double travel;

  const CycleVendorLogo({
    super.key,
    required this.width,
    required this.height,
    this.travel = 7,
  });

  @override
  State<CycleVendorLogo> createState() => _CycleVendorLogoState();
}

class _CycleVendorLogoState extends State<CycleVendorLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motionAllowed =
        !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.accessibleNavigationOf(context) &&
        TickerMode.valuesOf(context).enabled;
    if (motionAllowed && !_motion.isAnimating) {
      _motion.repeat(reverse: true);
    } else if (!motionAllowed && _motion.isAnimating) {
      _motion.stop();
      _motion.value = 0.5;
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: '${Brand.appName} cycle vendor',
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _motion,
          builder: (context, child) {
            final t = Curves.easeInOutSine.transform(_motion.value);
            // One restrained arc per pass keeps the bicycle's glide calm and
            // avoids the repeated bobble caused by a full sine wave.
            final bob = math.sin(t * math.pi);
            return Transform.translate(
              offset: Offset((t - 0.5) * 2 * widget.travel, -bob * 1.4),
              child: Transform.rotate(angle: -bob * 0.003, child: child),
            );
          },
          child: SizedBox(
            width: widget.width,
            height: widget.height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppColors.secondary.withValues(alpha: 0.18),
                        AppColors.tertiary.withValues(alpha: 0.07),
                        Colors.transparent,
                      ],
                      stops: const [0, 0.52, 1],
                    ),
                  ),
                ),
                Image.asset(
                  'assets/brand/feriwala_cycle_vendor.png',
                  cacheWidth: 1024,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                  excludeFromSemantics: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The app logo: the feriwala with his basket (the same picture as the
/// launcher icon) on a cream tile with a slim raised edge. It stays still so
/// it reads clearly; the edge and glow follow the theme (warm sand over the
/// cream page, violet over deep space).
class BrandMark extends StatelessWidget {
  final double size;
  const BrandMark({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    final s = size;
    final px = (s * MediaQuery.devicePixelRatioOf(context)).ceil();
    final radius = BorderRadius.circular(s * 0.28);
    final light = AppColors.light;
    final sides = light
        ? const [Color(0xFFE2CFB3), Color(0xFFC39F72)]
        : const [Color(0xFF7A66A8), Color(0xFF3E3163)];
    final glow = light
        ? const Color(0xFF8A5A33).withValues(alpha: 0.20)
        : AppColors.primary.withValues(alpha: 0.45);
    final edge = light
        ? const Color(0xFFE3D3BD)
        : Colors.white.withValues(alpha: 0.7);
    final depth = s * 0.06;
    return Semantics(
      image: true,
      label: '${Brand.appName} logo',
      child: SizedBox(
        width: s,
        height: s + depth,
        child: Stack(
          children: [
            // The raised edge under the tile.
            Positioned(
              left: 0,
              right: 0,
              top: depth,
              height: s,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: radius,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: sides,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: glow,
                      blurRadius: s * 0.3,
                      offset: Offset(0, s * 0.06),
                    ),
                  ],
                ),
              ),
            ),
            // The face: cream tile with the feriwala filling most of it.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: s,
              child: Container(
                decoration: BoxDecoration(
                  color: logoCream,
                  borderRadius: radius,
                  border: Border.all(color: edge, width: s > 60 ? 1.5 : 1),
                ),
                padding: EdgeInsets.all(s * 0.06),
                child: Image.asset(
                  'assets/brand/logo_emblem.png',
                  cacheWidth: px.clamp(48, 512),
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Word mark: [Brand.wordmarkMain] + [Brand.wordmarkSuffix].
class BrandWordmark extends StatelessWidget {
  final double size;
  const BrandWordmark({super.key, this.size = 22});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        GradientText(
          Brand.wordmarkMain,
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.w800,
            height: 1.2,
            letterSpacing: -0.6,
          ),
          gradient: LinearGradient(
            colors: AppColors.light
                ? const [Color(0xFF1F2A24), Color(0xFF8A3B19), Color(0xFFBA5328)]
                : const [Colors.white, Color(0xFFE9D5FF), Color(0xFFF0ABFC)],
          ),
        ),
        Text(
          Brand.wordmarkSuffix,
          style: TextStyle(
            fontSize: size * 0.62,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryLight,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }
}
