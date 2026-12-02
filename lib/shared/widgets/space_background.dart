/// MODULE: Space background — The animated scene behind every screen.
/// Dark theme: a drifting violet nebula, a crisp starfield, twinkling stars
/// and the odd shooting star. Light theme: warm paper with a slow sunrise
/// haze and floating golden motes in the logo colours. Both have scroll
/// parallax and stay smooth on 90/120 Hz phones (see [SpaceBackground]).
///
/// Contains: SpaceBackground, _SpaceBackgroundState, _Twinkle, _Shot,
/// _RickshawArtPainter, _SpacePainter, _FallbackPainter, ParallaxScroll.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/theme/app_theme.dart';

/// Global parallax signal. Scroll views nudge this so the nebula drifts
/// with the content, giving the whole app a sense of depth.
final ValueNotifier<Offset> nebulaParallax = ValueNotifier(Offset.zero);

/// When true (the default) the background is animated. Shoppers can switch
/// to a still scene in Account; phones that ask for reduced motion always
/// get the still scene.
final ValueNotifier<bool> liveNebula = ValueNotifier(true);

/// How much taller than the screen the images are, so parallax can slide
/// them without revealing an edge.
const _parallaxSlack = 0.12;

/// The animated deep-space background.
///
/// How it stays cheap at 120 Hz:
/// * The nebula shader (the expensive part) renders into a small image,
///   about a third of the screen's size, 30 times a second. The clouds have
///   no hard edges, so scaling the image up looks the same as full size.
/// * The starfield is rendered once, sharp, and only moved for parallax.
/// * Twinkling stars are a few dozen dots; a shooting star is animated at
///   the full frame rate only while it crosses the screen.
/// * Parallax is applied when drawing, so it follows scrolling at the
///   screen's full rate.
/// * If the phone still can't keep up (frames repeatedly over budget), the
///   scene stops moving for the rest of the session.
class SpaceBackground extends StatefulWidget {
  final Widget child;
  const SpaceBackground({super.key, required this.child});

  @override
  State<SpaceBackground> createState() => _SpaceBackgroundState();
}

/// A star that slowly brightens and fades.
class _Twinkle {
  final Offset at; // 0..1 of the screen
  final double size;
  final double speed;
  final double phase;
  final bool glint; // the brightest few get a cross-shaped glint
  const _Twinkle(this.at, this.size, this.speed, this.phase, this.glint);
}

/// A shooting star: where it starts, which way it flies, and when.
class _Shot {
  final Offset from; // 0..1 of the screen
  final Offset dir; // unit vector
  final double length; // fraction of the screen width
  final Duration start;
  const _Shot(this.from, this.dir, this.length, this.start);

  static const duration = Duration(milliseconds: 900);
}

class _SpaceBackgroundState extends State<SpaceBackground>
    with SingleTickerProviderStateMixin {
  static const _nebulaScale = 0.34; // nebula image size vs the screen
  static const _nebulaEvery = Duration(milliseconds: 33); // ~30 updates/s

  ui.FragmentShader? _nebulaShader;
  ui.FragmentShader? _starShader;
  bool _shaderLoading = false;
  ui.Image? _nebula;
  ui.Image? _stars;
  ui.Image? _art;
  Size? _starsFor;

  late final Ticker _ticker;
  Duration _elapsed = Duration.zero;
  Duration _lastNebula = -_nebulaEvery;
  final _repaint = ValueNotifier<int>(0);

  final _random = math.Random(7);
  late final List<_Twinkle> _twinkles = List.generate(34, (i) {
    final r = math.Random(i * 97 + 13);
    return _Twinkle(
      Offset(r.nextDouble(), r.nextDouble()),
      0.7 + r.nextDouble() * 1.1,
      0.6 + r.nextDouble() * 1.4,
      r.nextDouble() * math.pi * 2,
      i < 5,
    );
  });
  _Shot? _shot;
  Duration _nextShot = const Duration(seconds: 4);

  bool _reduceMotion = false;

  /// Set when this phone can't animate the scene and keep its frame rate.
  bool _economy = false;
  double _refreshRate = 60;
  int _framesSeen = 0;
  int _framesLate = 0;
  int _badWindows = 0;

  bool get _isLive => liveNebula.value && !_reduceMotion && !_economy;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    liveNebula.addListener(_onLiveChanged);
    lightMode.addListener(_onThemeChanged);
    _loadShader();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _refreshRate = View.maybeOf(context)?.display.refreshRate ?? 60;
    final reduceMotion =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    if (_reduceMotion != reduceMotion) {
      _reduceMotion = reduceMotion;
      _onLiveChanged();
    }
  }

  Future<void> _loadShader() async {
    if (_shaderLoading) return;
    _shaderLoading = true;
    try {
      final program = await ui.FragmentProgram.fromAsset('shaders/nebula.frag');
      if (!mounted) return;
      _nebulaShader = program.fragmentShader();
      _starShader = program.fragmentShader();
      _onLiveChanged();
    } catch (e) {
      debugPrint('Space shader unavailable, using fallback: $e');
    } finally {
      _shaderLoading = false;
    }
  }

  void _onLiveChanged() {
    if (!mounted) return;
    if (_isLive && _nebulaShader != null) {
      if (!_ticker.isActive) {
        _lastNebula = -_nebulaEvery;
        _ticker.start();
        SchedulerBinding.instance.addTimingsCallback(_onTimings);
      }
    } else {
      _stopTicker();
    }
    setState(() {});
  }

  /// New theme: redraw the scene and re-bake the art in its colours.
  void _onThemeChanged() {
    if (!mounted) return;
    _starsFor = null;
    _shot = null;
    _renderNebula();
    _repaint.value++;
    setState(() {});
  }

  void _stopTicker() {
    if (_ticker.isActive) _ticker.stop();
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  }

  void _tick(Duration elapsed) {
    _elapsed = elapsed;
    var changed = false;
    if (elapsed - _lastNebula >= _nebulaEvery) {
      _lastNebula = elapsed;
      _renderNebula();
      changed = true;
    }
    // Shooting stars: one every 6 to 14 seconds.
    if (_shot == null && elapsed >= _nextShot && !AppColors.light) {
      final fromLeft = _random.nextBool();
      final angle = (fromLeft ? 0.42 : math.pi - 0.42) +
          (_random.nextDouble() - 0.5) * 0.3;
      _shot = _Shot(
        Offset(
          fromLeft ? _random.nextDouble() * 0.5 : 0.5 + _random.nextDouble() * 0.5,
          _random.nextDouble() * 0.35,
        ),
        Offset(math.cos(angle), math.sin(angle)),
        0.18 + _random.nextDouble() * 0.12,
        elapsed,
      );
    }
    if (_shot != null) {
      if (elapsed - _shot!.start > _Shot.duration) {
        _shot = null;
        _nextShot =
            elapsed + Duration(milliseconds: 6000 + _random.nextInt(8000));
      }
      changed = true; // full frame rate while a star is flying
    }
    if (changed) _repaint.value++;
  }

  /// Renders the nebula at the current time into the small image.
  void _renderNebula() {
    final shader = _nebulaShader;
    final size = _screen;
    if (shader == null || size == null || size.isEmpty) return;
    final w = math.max(8, (size.width * _nebulaScale).round());
    final h = math.max(
      8,
      (size.height * (1 + _parallaxSlack) * _nebulaScale).round(),
    );
    shader
      ..setFloat(0, w.toDouble())
      ..setFloat(1, h.toDouble())
      ..setFloat(2, 12 + _elapsed.inMicroseconds / 1e6)
      ..setFloat(3, 0)
      ..setFloat(4, 0)
      ..setFloat(5, 1)
      ..setFloat(6, AppColors.light ? 2 : 0);
    final rec = ui.PictureRecorder();
    Canvas(rec).drawRect(
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..shader = shader,
    );
    final picture = rec.endRecording();
    final image = picture.toImageSync(w, h);
    picture.dispose();
    _nebula?.dispose();
    _nebula = image;
  }

  /// Renders the sharp starfield once per screen size.
  void _renderStars(Size size) {
    final shader = _starShader;
    if (shader == null || size.isEmpty) return;
    _starsFor = size;
    final density = math.min(
      2.0,
      View.maybeOf(context)?.devicePixelRatio ?? 2.0,
    );
    final w = (size.width * density).round();
    final h = (size.height * (1 + _parallaxSlack) * density).round();
    shader
      ..setFloat(0, w.toDouble())
      ..setFloat(1, h.toDouble())
      ..setFloat(2, 0)
      ..setFloat(3, 0)
      ..setFloat(4, 0)
      ..setFloat(5, 1)
      ..setFloat(6, 1);
    final rec = ui.PictureRecorder();
    Canvas(rec).drawRect(
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..shader = shader,
    );
    final picture = rec.endRecording();
    final image = picture.toImageSync(w, h);
    picture.dispose();
    _stars?.dispose();
    _stars = image;

    // The rickshaw-art edging, faded, as an image: drawing it this way
    // needs no full-screen opacity layer on every frame.
    final artRec = ui.PictureRecorder();
    final art = Canvas(artRec)..scale(density);
    art.saveLayer(
      Offset.zero & size,
      Paint()..color = Color.fromRGBO(0, 0, 0, AppColors.light ? 0.20 : 0.14),
    );
    _RickshawArtPainter(light: AppColors.light).paint(art, size);
    art.restore();
    final artPicture = artRec.endRecording();
    final artImage = artPicture.toImageSync(
      (size.width * density).round(),
      (size.height * density).round(),
    );
    artPicture.dispose();
    _art?.dispose();
    _art = artImage;
  }

  /// Watches real frame times. If many frames miss the screen's budget for
  /// several seconds in a row, the scene stops moving (this session only).
  void _onTimings(List<ui.FrameTiming> timings) {
    final budget = Duration(microseconds: (1e6 / _refreshRate).round());
    for (final t in timings) {
      _framesSeen++;
      if (t.buildDuration > budget || t.rasterDuration > budget) {
        _framesLate++;
      }
    }
    if (_framesSeen < 120) return;
    final late = _framesLate / _framesSeen;
    _framesSeen = 0;
    _framesLate = 0;
    _badWindows = late > 0.25 ? _badWindows + 1 : 0;
    if (_badWindows >= 3 && mounted) {
      debugPrint('Space background: frames over budget, holding it still.');
      _economy = true;
      _onLiveChanged();
    }
  }

  Size? _screen;

  @override
  void dispose() {
    liveNebula.removeListener(_onLiveChanged);
    lightMode.removeListener(_onThemeChanged);
    _stopTicker();
    _ticker.dispose();
    _nebulaShader?.dispose();
    _starShader?.dispose();
    _nebula?.dispose();
    _stars?.dispose();
    _art?.dispose();
    _repaint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (_nebulaShader != null && _screen != size) {
      _screen = size;
      _renderNebula();
    }
    if (_starShader != null && _starsFor != size) _renderStars(size);
    final scene = _nebula != null && _stars != null && _art != null;
    final CustomPainter painter = scene
        ? _SpacePainter(this, still: !_isLive, parallax: !_reduceMotion)
        : _FallbackPainter(light: AppColors.light);
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: AppColors.surface),
        RepaintBoundary(
          child: CustomPaint(painter: painter, size: Size.infinite),
        ),
        // Before the scene is ready: the same dimming veil and art edging
        // as widgets (the scene draws them itself).
        if (!scene)
          DecoratedBox(
            decoration: BoxDecoration(gradient: _SpacePainter.veil),
          ),
        if (!scene)
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: AppColors.light ? 0.20 : 0.14,
                child: CustomPaint(
                  painter: _RickshawArtPainter(light: AppColors.light),
                ),
              ),
            ),
          ),
        widget.child,
      ],
    );
  }
}

/// Very restrained nod to the floral scrollwork and jewel colours of
/// Bangladeshi rickshaw painting. Kept to the outer edges so the catalogue
/// remains the visual focus.
class _RickshawArtPainter extends CustomPainter {
  /// Light theme: terracotta, leaf green and mustard from the logo.
  final bool light;
  const _RickshawArtPainter({this.light = false});

  @override
  void paint(Canvas canvas, Size size) {
    final scale = (size.shortestSide / 10).clamp(28.0, 42.0);
    _motif(
      canvas,
      Offset(size.width - scale * 0.48, size.height * 0.19),
      scale,
      light ? const Color(0xFFC48A2C) : const Color(0xFFF3C98B),
      light ? const Color(0xFFBA5328) : const Color(0xFFED7AAE),
      flip: true,
    );
    _motif(
      canvas,
      Offset(scale * 0.48, size.height * 0.73),
      scale * 0.82,
      light ? const Color(0xFF5F8A36) : const Color(0xFF65D5CF),
      light ? const Color(0xFFBA5328) : const Color(0xFFB77AF0),
    );
  }

  void _motif(
    Canvas canvas,
    Offset origin,
    double unit,
    Color leafColor,
    Color flowerColor, {
    bool flip = false,
  }) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    if (flip) canvas.scale(-1, 1);

    final lineColor = (light ? const Color(0xFF9A6A1E) : const Color(0xFFF3C98B))
        .withValues(alpha: 0.18);
    final line = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final vine = Path()
      ..moveTo(0, unit * 1.9)
      ..cubicTo(
        -unit * 0.35,
        unit * 1.15,
        unit * 0.1,
        unit * 0.85,
        -unit * 0.2,
        unit * 0.35,
      )
      ..cubicTo(
        -unit * 0.52,
        -unit * 0.1,
        -unit * 0.02,
        -unit * 0.2,
        unit * 0.08,
        -unit * 0.72,
      )
      ..cubicTo(
        unit * 0.18,
        -unit * 1.25,
        -unit * 0.38,
        -unit * 1.5,
        -unit * 0.7,
        -unit * 1.36,
      );
    canvas.drawPath(vine, line);

    _leaf(canvas, Offset(-unit * 0.24, unit * 0.43), -0.85, unit, leafColor);
    _leaf(canvas, Offset(-unit * 0.15, -unit * 0.12), 0.78, unit, flowerColor);
    _leaf(canvas, Offset(-unit * 0.1, unit * 1.02), -0.8, unit, flowerColor);
    _flower(
      canvas,
      Offset(-unit * 0.69, -unit * 1.35),
      unit * 0.24,
      flowerColor,
    );
    _flower(canvas, Offset(-unit * 0.18, unit * 0.35), unit * 0.31, leafColor);

    final dot = Paint()..color = lineColor.withValues(alpha: 0.72);
    for (final point in [
      Offset(unit * 0.22, -unit * 0.72),
      Offset(unit * 0.3, unit * 0.42),
      Offset(-unit * 0.55, unit * 0.96),
    ]) {
      canvas.drawCircle(point, 1.6, dot);
      final diamond = Path()
        ..moveTo(point.dx, point.dy - 4)
        ..lineTo(point.dx + 3, point.dy)
        ..lineTo(point.dx, point.dy + 4)
        ..lineTo(point.dx - 3, point.dy)
        ..close();
      canvas.drawPath(
        diamond,
        Paint()
          ..color = lineColor.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
    }
    canvas.restore();
  }

  void _leaf(
    Canvas canvas,
    Offset center,
    double angle,
    double unit,
    Color color,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final shape = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(0, -unit * 0.17),
        width: unit * 0.15,
        height: unit * 0.38,
      ),
      Radius.circular(unit * 0.09),
    );
    canvas.drawRRect(
      shape,
      Paint()
        ..color = color.withValues(alpha: 0.07)
        ..style = PaintingStyle.fill,
    );
    canvas.drawRRect(
      shape,
      Paint()
        ..color = color.withValues(alpha: 0.20)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
    canvas.drawLine(
      Offset.zero,
      Offset(0, -unit * 0.32),
      Paint()
        ..color = color.withValues(alpha: 0.18)
        ..strokeWidth = 0.7,
    );
    canvas.restore();
  }

  void _flower(Canvas canvas, Offset center, double radius, Color color) {
    final stroke = Paint()
      ..color = color.withValues(alpha: 0.23)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.95;
    final fill = Paint()..color = color.withValues(alpha: 0.045);
    for (var i = 0; i < 8; i++) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(i * math.pi / 4);
      final petal = Rect.fromCenter(
        center: Offset(0, -radius * 0.67),
        width: radius * 0.56,
        height: radius * 0.74,
      );
      canvas.drawOval(petal, fill);
      canvas.drawOval(petal, stroke);
      canvas.restore();
    }
    canvas.drawCircle(center, radius * 0.17, fill);
    canvas.drawCircle(center, radius * 0.17, stroke);
  }

  @override
  bool shouldRepaint(covariant _RickshawArtPainter oldDelegate) =>
      oldDelegate.light != light;
}

/// Draws the whole scene. Dark: nebula, stars, twinkles, a shooting star.
/// Light: the sunrise haze and floating golden motes. Then the veil that
/// keeps the shop readable and the rickshaw-art edging. Each layer moves at its own
/// depth when the content scrolls.
class _SpacePainter extends CustomPainter {
  final _SpaceBackgroundState state;
  final bool still;
  final bool parallax;
  _SpacePainter(this.state, {required this.still, required this.parallax})
    : super(
        repaint: Listenable.merge([
          state._repaint,
          if (parallax) nebulaParallax,
        ]),
      );

  static const _starColor = Color(0xFFEDE9FE);

  /// Mote colours for the light theme: mustard and terracotta.
  static const _moteColors = [Color(0xFFD9A441), Color(0xFFE0B25A)];

  /// Keeps the catalogue dominant: the scene is atmosphere, not decoration.
  static LinearGradient get veil => AppColors.light ? _lightVeil : _darkVeil;

  static const _darkVeil = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0, 0.24, 0.66, 1],
    colors: [
      Color(0x3A090812),
      Color(0x680D0B18),
      Color(0x790A0A14),
      Color(0x68090A13),
    ],
  );

  static const _lightVeil = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0, 0.24, 0.66, 1],
    colors: [
      Color(0x1AFBF7F1),
      Color(0x40FBF7F1),
      Color(0x55F9F4EC),
      Color(0x40F7F1E7),
    ],
  );

  @override
  void paint(Canvas canvas, Size size) {
    final nebula = state._nebula;
    final stars = state._stars;
    final art = state._art;
    if (nebula == null || stars == null || art == null) return;
    final scroll = parallax ? nebulaParallax.value.dy : 0.0;
    final slack = size.height * _parallaxSlack;
    double shift(double depth) => -(scroll * depth).clamp(0.0, 1.0) * slack;
    final smooth = Paint()..filterQuality = FilterQuality.medium;

    void layer(ui.Image image, double depth) => canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(0, shift(depth), size.width, size.height + slack),
      smooth,
    );

    layer(nebula, 0.15);
    final t = still ? 1.0 : state._elapsed.inMicroseconds / 1e6;
    final dy = shift(0.45);
    final dot = Paint();
    if (AppColors.light) {
      // Golden motes drifting slowly upwards through the morning light.
      for (final (i, s) in state._twinkles.indexed) {
        final wave = 0.5 + 0.5 * math.sin(t * s.speed * 0.7 + s.phase);
        final y = (s.at.dy - t * 0.006 * s.speed) % 1.0;
        final x = s.at.dx + 0.012 * math.sin(t * 0.35 * s.speed + s.phase);
        final c = Offset(x * size.width, y * size.height + dy);
        final color = _moteColors[i % 2];
        dot.color = color.withValues(alpha: 0.03 + 0.04 * wave);
        canvas.drawCircle(c, s.size * 3.6, dot);
        dot.color = color.withValues(alpha: 0.12 + 0.18 * wave);
        canvas.drawCircle(c, s.size * 0.9, dot);
      }
    } else {
      layer(stars, 0.30);
      _drawStars(canvas, size, t, dy, dot);
    }

    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = veil.createShader(Offset.zero & size),
    );
    canvas.drawImageRect(
      art,
      Rect.fromLTWH(0, 0, art.width.toDouble(), art.height.toDouble()),
      Offset.zero & size,
      smooth,
    );
  }

  /// Twinkling stars (nearest layer) and a shooting star while one flies.
  void _drawStars(Canvas canvas, Size size, double t, double dy, Paint dot) {
    for (final s in state._twinkles) {
      final wave = 0.5 + 0.5 * math.sin(t * s.speed + s.phase);
      final a = 0.25 + 0.75 * wave * wave;
      final c = Offset(s.at.dx * size.width, s.at.dy * size.height + dy);
      dot.color = _starColor.withValues(alpha: a * 0.16);
      canvas.drawCircle(c, s.size * 3.2, dot);
      dot.color = _starColor.withValues(alpha: a);
      canvas.drawCircle(c, s.size * 0.62, dot);
      if (s.glint) {
        dot
          ..color = _starColor.withValues(alpha: a * 0.45)
          ..strokeWidth = 0.8;
        final r = s.size * 6.5 * (0.6 + 0.4 * wave);
        canvas
          ..drawLine(c - Offset(r, 0), c + Offset(r, 0), dot)
          ..drawLine(c - Offset(0, r), c + Offset(0, r), dot);
      }
    }

    // A shooting star while one is flying.
    final shot = state._shot;
    if (!still && shot != null) {
      final p = ((state._elapsed - shot.start).inMicroseconds /
              _Shot.duration.inMicroseconds)
          .clamp(0.0, 1.0);
      final travel = size.width * 0.9 * Curves.easeOutCubic.transform(p);
      final head =
          Offset(shot.from.dx * size.width, shot.from.dy * size.height) +
          shot.dir * travel;
      final fade = math.sin(p * math.pi);
      final tail = head - shot.dir * (shot.length * size.width * fade);
      canvas.drawLine(
        tail,
        head,
        Paint()
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..shader = ui.Gradient.linear(tail, head, [
            _starColor.withValues(alpha: 0),
            _starColor.withValues(alpha: 0.9 * fade),
          ]),
      );
      canvas.drawCircle(
        head,
        2.6,
        Paint()..color = _starColor.withValues(alpha: 0.35 * fade),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpacePainter old) =>
      old.state != state || old.still != still || old.parallax != parallax;
}

class _FallbackPainter extends CustomPainter {
  final bool light;
  const _FallbackPainter({required this.light});

  static final _stars = List.generate(64, (i) {
    final r = math.Random(i * 31 + 7);
    return (Offset(r.nextDouble(), r.nextDouble()), r.nextDouble());
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: light
              ? const [Color(0xFFFBF7F1), Color(0xFFF3EADC)]
              : const [Color(0xFF080313), Color(0xFF150930)],
        ).createShader(rect),
    );
    void orb(Offset c, double r, Color col) => canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(colors: [col, col.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: c, radius: r)),
    );
    orb(
      Offset(size.width * 0.25, size.height * 0.2),
      size.width * 0.8,
      AppColors.primary.withValues(alpha: 0.20),
    );
    orb(
      Offset(size.width * 0.9, size.height * 0.7),
      size.width * 0.7,
      AppColors.secondary.withValues(alpha: 0.10),
    );
    if (light) return;
    final paint = Paint();
    for (final (o, s) in _stars) {
      paint.color = Colors.white.withValues(alpha: 0.04 + 0.12 * s);
      canvas.drawCircle(
        Offset(o.dx * size.width, o.dy * size.height),
        0.4 + s * 0.65,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FallbackPainter oldDelegate) =>
      oldDelegate.light != light;
}

/// Wrap a scrollable to feed its offset into the nebula parallax.
class ParallaxScroll extends StatelessWidget {
  final Widget child;
  const ParallaxScroll({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollUpdateNotification>(
      onNotification: (n) {
        if (!MediaQuery.disableAnimationsOf(context) &&
            !MediaQuery.accessibleNavigationOf(context) &&
            n.metrics.axis == Axis.vertical &&
            n.depth == 0) {
          nebulaParallax.value = Offset(0, n.metrics.pixels / 900);
        }
        return false;
      },
      child: child,
    );
  }
}
