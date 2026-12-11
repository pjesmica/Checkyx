import 'package:flutter/services.dart';

import '../models/event_settings.dart';

enum FeedbackKind { valid, warning, invalid, click, match, mismatch }

/// Zvuk i vibracija pri skeniranju.
/// Zvuk koristi sistemske zvukove telefona (bez dodatnih fajlova).
class ScanFeedback {
  static Future<void> play(
    FeedbackKind kind, {
    required FeedbackMode mode,
    bool sound = true,
    bool vibrate = true,
  }) async {
    if (mode == FeedbackMode.muted) return;
    final withSound = mode == FeedbackMode.soundAndVibrate && sound;

    switch (kind) {
      case FeedbackKind.click:
        if (withSound) SystemSound.play(SystemSoundType.click);
        if (vibrate) HapticFeedback.selectionClick();
      case FeedbackKind.valid:
      case FeedbackKind.match:
        if (withSound) SystemSound.play(SystemSoundType.click);
        if (vibrate) HapticFeedback.mediumImpact();
      case FeedbackKind.warning:
        if (withSound) SystemSound.play(SystemSoundType.alert);
        if (vibrate) HapticFeedback.heavyImpact();
      case FeedbackKind.invalid:
      case FeedbackKind.mismatch:
        if (withSound) SystemSound.play(SystemSoundType.alert);
        if (vibrate) {
          HapticFeedback.vibrate();
          await Future<void>.delayed(const Duration(milliseconds: 180));
          HapticFeedback.vibrate();
        }
    }
  }
}
