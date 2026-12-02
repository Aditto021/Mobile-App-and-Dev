/// MODULE: Brand logo widgets — The FeriWala logo (the walking feriwala with
/// a basket of fresh goods), its emblem tile and the word mark.
///
/// The logo art is cream with dark line work, so it always sits on its own
/// cream card on top of the dark space theme. All logo images are made from
/// tool/brand/feriwala_logo.webp by tool/gen_icons_test.dart.
///
/// Contains: BrandLogoCard, _BrandLogoCardState, BrandMark, BrandWordmark.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/config/brand_config.dart';
import '../../core/theme/app_theme.dart';
import 'glass_widgets.dart';

/// The logo's paper colour.
const logoCream = Color(0xFFF9F5F0);

/// The full logo (emblem + "Feriwala"), gently gliding on the splash screen.
class BrandLogoCard extends StatefulWidget {
  /// Full logo image, also precached by the splash screen.
  static const image = ResizeImage(
    AssetImage('assets/brand/logo_full.png'),
    width: 780,
  );

  /// Width ÷ height of the logo image.
  static const aspect = 780 / 869;

  final double width;
  final double travel;

  const BrandLogoCard({super.key, required this.width, this.travel = 3});

  @override
  State<BrandLogoCard> createState() => _BrandLogoCardState();
}

class _BrandLogoCardState extends State<BrandLogoCard>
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
    final w = widget.width;
    final pad = w * 0.07;
    return Semantics(
      image: true,
      label: '${Brand.appName} logo',
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _motion,
          builder: (context, child) {
            final t = Curves.easeInOutSine.transform(_motion.value);
            // One calm arc per pass, like the vendor's unhurried stride.
            final bob = math.sin(t * math.pi);
            return Transform.translate(
              offset: Offset((t - 0.5) * 2 * widget.travel, -bob * 2),
              child: child,
            );
          },
          child: Container(
            width: w,
            padding: EdgeInsets.all(pad),
            decoration: BoxDecoration(
              color: logoCream,
              borderRadius: BorderRadius.circular(w * 0.12),
              boxShadow: [
                BoxShadow(
                  color: AppColors.violet.withValues(alpha: 0.45),
                  blurRadius: 48,
                  spreadRadius: 2,
                ),
                BoxShadow(
                  color: AppColors.champagne.withValues(alpha: 0.18),
                  blurRadius: 18,
                ),
              ],
            ),
            child: AspectRatio(
              aspectRatio: BrandLogoCard.aspect,
              child: const Image(
                image: BrandLogoCard.image,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                excludeFromSemantics: true,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The app mark: the feriwala emblem on a rounded cream tile, the same
/// picture as the launcher icon.
class BrandMark extends StatelessWidget {
  final double size;
  const BrandMark({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    final px = (size * MediaQuery.devicePixelRatioOf(context)).ceil();
    return Semantics(
      image: true,
      label: '${Brand.appName} logo',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: logoCream,
          borderRadius: BorderRadius.circular(size * 0.28),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.6),
            width: size > 60 ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.violet.withValues(alpha: 0.40),
              blurRadius: size * 0.35,
              offset: Offset(0, size * 0.06),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.asset(
          'assets/brand/logo_emblem.png',
          cacheWidth: px.clamp(48, 512),
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          excludeFromSemantics: true,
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
          gradient: const LinearGradient(
            colors: [Colors.white, Color(0xFFE9D5FF), Color(0xFFF0ABFC)],
          ),
        ),
        Text(
          Brand.wordmarkSuffix,
          style: TextStyle(
            fontSize: size * 0.62,
            fontWeight: FontWeight.w600,
            color: AppColors.violetLight,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }
}
