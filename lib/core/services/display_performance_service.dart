/// MODULE: Display performance service — Asks Android for the phone's highest
/// screen refresh rate (90/120 Hz) and, on such screens, lines touch input
/// up with the frames so scrolling stays smooth.
///
/// Contains: DisplayPerformance.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';

class DisplayPerformance {
  /// Touch samples are read this far behind the frame time. A 90/120 Hz
  /// phone samples touch at least every 8 ms and delivers it within a
  /// frame, so 20 ms always has samples on both sides: smooth, with far
  /// less lag than Flutter's 60 Hz default (38 ms).
  static const samplingOffset = Duration(milliseconds: -20);

  static Future<void> configure() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      // Preserve native resolution and request the fastest supported mode.
      // Repeat on resume because Android may reset the preference in background.
      await FlutterDisplayMode.setHighRefreshRate();
      final hz = (await FlutterDisplayMode.active).refreshRate;
      useTouchResampling(hz);
    } catch (error) {
      debugPrint('Display mode unavailable: $error');
    }
  }

  /// On screens faster than 60 Hz, touch events and frames don't line up
  /// (a frame can get one sample or three), which shows as a slight judder
  /// while scrolling. Resampling gives every frame the finger position at
  /// exactly that frame's time.
  static void useTouchResampling(double refreshRate) {
    final binding = GestureBinding.instance;
    final high = refreshRate > 61;
    binding.resamplingEnabled = high;
    if (high) binding.samplingOffset = samplingOffset;
  }
}
