/// MODULE: Brand logo widgets — The gliding cycle vendor shown when the app
/// opens, the app logo (the walking feriwala with his basket, the same
/// picture as the launcher icon) as a walking 3D tile, and the word mark.
///
/// The logo art is cream with dark line work, so it sits on its own cream
/// tile on top of either theme. Logo images are made from
/// tool/brand/feriwala_logo.webp by tool/gen_icons_test.dart.
///
/// Contains: CycleVendorLogo, _CycleVendorLogoState, BrandMark,
/// _BrandMarkState, BrandWordmark.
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

/// The app logo, alive: the walking feriwala (the same picture as the
/// launcher icon) on a cream tile that turns slowly in 3D, with a visible
/// edge for depth and light sliding over its face. The feriwala steps with
/// a gentle walking bob and sway, about one stride every 1.2 s.
///
/// Phones that ask for less motion get the still 3D tile.
class BrandMark extends StatefulWidget {
  final double size;
  const BrandMark({super.key, this.size = 64});

  @override
  State<BrandMark> createState() => _BrandMarkState();
}

class _BrandMarkState extends State<BrandMark>
    with SingleTickerProviderStateMixin {
  /// One full 3D turn (left, right, back) holds four strides.
  late final AnimationController _walk = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motionAllowed =
        !MediaQuery.disableAnimationsOf(context) &&
        !MediaQuery.accessibleNavigationOf(context) &&
        TickerMode.valuesOf(context).enabled;
    if (motionAllowed && !_walk.isAnimating) {
      _walk.repeat();
    } else if (!motionAllowed && _walk.isAnimating) {
      _walk.stop();
      _walk.value = 0;
    }
  }

  @override
  void dispose() {
    _walk.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final px = (s * MediaQuery.devicePixelRatioOf(context)).ceil();
    final radius = BorderRadius.circular(s * 0.28);
    // The figure fills most of the tile so it reads even at 40 px.
    final emblem = Padding(
      padding: EdgeInsets.all(s * 0.06),
      child: Image.asset(
        'assets/brand/logo_emblem.png',
        cacheWidth: px.clamp(48, 512),
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
      ),
    );
    return Semantics(
      image: true,
      label: '${Brand.appName} logo',
      // Only this small tile repaints while it moves.
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _walk,
          child: emblem,
          builder: (context, emblem) {
            // The tile's sides and glow pick up the theme: warm sand over the
            // cream page, violet over deep space.
            final light = AppColors.light;
            final sides = light
                ? const [Color(0xFFE2CFB3), Color(0xFFC39F72)]
                : const [Color(0xFF7A66A8), Color(0xFF3E3163)];
            final glow = light
                ? const Color(0xFF8A5A33).withValues(alpha: 0.22)
                : AppColors.primary.withValues(alpha: 0.45);
            final edge = light
                ? const Color(0xFFE3D3BD)
                : Colors.white.withValues(alpha: 0.7);
            final a = _walk.value * 2 * math.pi;
            final turn = math.sin(a) * 0.32; // slow turn left and right
            final tilt = math.cos(a) * 0.07;
            final stride = math.sin(a * 4); // four steps per turn
            final bob = stride.abs(); // up as each foot pushes off
            final depth = s * 0.075;
            return Transform(
              alignment: Alignment.center,
              transform: _walk.value == 0
                  ? Matrix4.identity()
                  : (Matrix4.identity()
                      ..setEntry(3, 2, 0.0022)
                      ..rotateY(turn)
                      ..rotateX(tilt)),
              child: SizedBox.square(
                dimension: s,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // The tile's thickness, showing on the side it turns
                    // away from.
                    Positioned.fill(
                      child: Transform.translate(
                        offset: Offset(-turn * depth * 2.4, depth * 0.7),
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
                                blurRadius: s * 0.35,
                                offset: Offset(0, s * 0.08),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // The face: cream tile with the walking feriwala.
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: logoCream,
                          borderRadius: radius,
                          border: Border.all(
                            color: edge,
                            width: s > 60 ? 1.5 : 1,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: radius,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Transform.translate(
                                offset: Offset(0, -bob * s * 0.03),
                                child: Transform.rotate(
                                  angle: stride * 0.035,
                                  child: emblem,
                                ),
                              ),
                              // Light sliding across the face as it turns.
                              IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment(-1.6 + turn * 5, -1),
                                      end: Alignment(0.4 + turn * 5, 1),
                                      colors: [
                                        Colors.white.withValues(alpha: 0),
                                        Colors.white.withValues(
                                          alpha: 0.10 + turn.abs() * 0.7,
                                        ),
                                        Colors.white.withValues(alpha: 0),
                                      ],
                                      stops: const [0.35, 0.5, 0.65],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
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
