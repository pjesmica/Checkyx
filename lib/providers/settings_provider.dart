import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/enum_utils.dart';
import '../models/event_settings.dart';

/// Podešavanja ovog uređaja: tema (podrazumevano svetla) i zvuk/vibracija.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._prefs) {
    _load();
  }

  final SharedPreferences _prefs;
  static const _kTheme = 'cx_theme_mode';
  static const _kFeedback = 'cx_feedback_mode';

  ThemeMode _themeMode = ThemeMode.light;
  FeedbackMode _feedbackMode = FeedbackMode.soundAndVibrate;

  ThemeMode get themeMode => _themeMode;
  FeedbackMode get feedbackMode => _feedbackMode;

  void _load() {
    _themeMode = enumFromName(
      ThemeMode.values,
      _prefs.getString(_kTheme),
      ThemeMode.light,
    );
    _feedbackMode = enumFromName(
      FeedbackMode.values,
      _prefs.getString(_kFeedback),
      FeedbackMode.soundAndVibrate,
    );
  }

  void setThemeMode(ThemeMode mode) {
    _themeMode = mode;
    _prefs.setString(_kTheme, mode.name);
    notifyListeners();
  }

  void setFeedbackMode(FeedbackMode mode) {
    _feedbackMode = mode;
    _prefs.setString(_kFeedback, mode.name);
    notifyListeners();
  }

  void cycleFeedbackMode() => setFeedbackMode(_feedbackMode.next);
}
