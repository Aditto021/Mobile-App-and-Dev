// Turns the FeriWala logo (tool/brand/feriwala_logo.webp, 1024x1024 on
// cream) into every brand image the app, web and store listing use:
//   flutter test tool/gen_icons_test.dart
//   dart run flutter_launcher_icons
//   dart run flutter_native_splash:create
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The logo's paper colour (sampled from the source corners).
const cream = Color(0xFFF9F5F0);

/// Dark green-black of the logo's line art and lettering.
const ink = Color(0xFF1F2A24);

/// Where things sit in the 1024x1024 source (measured from its pixels).
const emblem = Rect.fromLTRB(380, 243, 644, 663); // vendor, basket and arch
const fullLogo = Rect.fromLTRB(254, 223, 772, 800); // emblem + "Feriwala"

late ui.Image source;

Future<void> save(String path, int w, int h, void Function(Canvas) draw) async {
  final rec = ui.PictureRecorder();
  draw(Canvas(rec));
  final img = await rec.endRecording().toImage(w, h);
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

final _smooth = Paint()..filterQuality = FilterQuality.high;

/// Crisper line art for small sizes: every colour moves 18% further away
/// from the paper colour, so lines and fills darken while the cream paper
/// itself stays exactly the same.
const _k = 1.18;
final _crisp = Paint()
  ..filterQuality = FilterQuality.high
  ..colorFilter = ColorFilter.matrix([
    _k, 0, 0, 0, (1 - _k) * 249, //
    0, _k, 0, 0, (1 - _k) * 245, //
    0, 0, _k, 0, (1 - _k) * 240, //
    0, 0, 0, 1, 0,
  ]);

/// Draws [part] of the source so its height is [height], centred on [c].
/// The emblem is drawn with [_crisp] contrast; the full logo as it is.
void place(Canvas canvas, Rect part, Offset c, double height) {
  final width = height * part.width / part.height;
  canvas.drawImageRect(
    source,
    part,
    Rect.fromCenter(center: c, width: width, height: height),
    part == emblem ? _crisp : _smooth,
  );
}

/// A square cream tile with the emblem: launcher icons and web icons.
Future<void> icon(String path, int size, {double emblemHeight = 0.78}) =>
    save(path, size, size, (canvas) {
      final s = size.toDouble();
      canvas.drawRect(Offset.zero & Size(s, s), Paint()..color = cream);
      place(canvas, emblem, Offset(s / 2, s / 2), s * emblemHeight);
    });

Future<void> loadFont(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(
      Future.value(ByteData.sublistView(File(f).readAsBytesSync())),
    );
  }
  await loader.load();
}

void text(
  Canvas canvas,
  String s,
  Offset at,
  double size,
  FontWeight weight,
  Color color, {
  double width = 600,
}) {
  final p = TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(
        fontFamily: 'Poppins',
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: 1.25,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: width);
  p.paint(canvas, at);
}

void main() {
  test('generate brand images', () async {
    final codec = await ui.instantiateImageCodec(
      File('tool/brand/feriwala_logo.webp').readAsBytesSync(),
    );
    source = (await codec.getNextFrame()).image;

    // The in-app logo (shown on a cream 3D tile over either theme). The
    // emblem fills the image; the tile adds its own margin.
    await save('assets/brand/logo_emblem.png', 512, 512, (canvas) {
      canvas.drawColor(cream, BlendMode.src);
      place(canvas, emblem, const Offset(256, 256), 512 * 0.97);
    });

    // Launcher icon (legacy square + web/PWA icons) and the adaptive-icon
    // foreground (the launcher-icons tool insets it by 16%, so the emblem
    // fills it and still stays inside every mask shape).
    await icon('assets/brand/icon.png', 1024, emblemHeight: 0.74);
    await icon('assets/brand/icon_fg.png', 1024, emblemHeight: 0.80);

    // Splash: a cream disc with the emblem on the dark launch screen. The
    // same image works for Android 12, which masks it to a 768px circle.
    await save('assets/brand/splash.png', 1152, 1152, (canvas) {
      canvas.drawCircle(const Offset(576, 576), 384, Paint()..color = cream);
      place(canvas, emblem, const Offset(576, 576), 520);
    });

    // Google Play listing.
    await icon('store/icon-512.png', 512, emblemHeight: 0.74);
    await loadFont('Poppins', [
      'assets/fonts/Poppins-SemiBold.ttf',
      'assets/fonts/Poppins-Medium.ttf',
    ]);
    await save('store/feature-graphic.png', 1024, 500, (canvas) {
      canvas.drawColor(cream, BlendMode.src);
      place(canvas, fullLogo, const Offset(262, 250), 420);
      canvas.drawRect(
        const Rect.fromLTWH(500, 150, 4, 200),
        Paint()..color = const Color(0xFFD9A441),
      );
      text(
        canvas,
        'Discover it. Love it.\nBring it home.',
        const Offset(536, 150),
        40,
        FontWeight.w600,
        ink,
        width: 460,
      );
      text(
        canvas,
        'Phones, gadgets, fashion and beauty,\ndelivered across Bangladesh.',
        const Offset(536, 268),
        22,
        FontWeight.w500,
        const Color(0xFF8A5A3C),
        width: 460,
      );
    });
  });
}
