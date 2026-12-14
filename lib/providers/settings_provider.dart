import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/enum_utils.dart';
import '../models/event_settings.dart';

/// Podešavanja ovog uređaja: zvuk/vibracija na skeneru.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._prefs) {
    _load();
  }

  final SharedPreferences _prefs;
  static const _kFeedback = 'cx_feedback_mode';

  FeedbackMode _feedbackMode = FeedbackMode.soundAndVibrate;

  FeedbackMode get feedbackMode => _feedbackMode;

  void _load() {
    _feedbackMode = enumFromName(
      FeedbackMode.values,
      _prefs.getString(_kFeedback),
      FeedbackMode.soundAndVibrate,
    );
  }

  void setFeedbackMode(FeedbackMode mode) {
    _feedbackMode = mode;
    _prefs.setString(_kFeedback, mode.name);
    notifyListeners();
  }

  void cycleFeedbackMode() => setFeedbackMode(_feedbackMode.next);
}
