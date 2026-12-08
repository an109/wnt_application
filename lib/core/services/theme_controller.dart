import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Holds the app's light/dark choice and remembers it between launches.
/// Defaults to dark; the user can switch to light from the drawer.
class ThemeController {
  ThemeController._();

  static const _prefsKey = 'app_theme_mode';

  /// Shows the Dark mode switch in the drawer. Set to false to hide it
  /// (e.g. for a release before every screen supports dark mode).
  static const bool showToggle = true;

  static final ValueNotifier<ThemeMode> mode =
      ValueNotifier<ThemeMode>(ThemeMode.dark);

  static bool get isDark => mode.value == ThemeMode.dark;

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey);
      // Dark unless the user picked light.
      mode.value = (showToggle && saved == 'light')
          ? ThemeMode.light
          : ThemeMode.dark;
    } catch (_) {
      mode.value = ThemeMode.dark;
    }
  }

  static Future<void> setDark(bool dark) async {
    mode.value = dark ? ThemeMode.dark : ThemeMode.light;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, dark ? 'dark' : 'light');
    } catch (_) {}
  }
}
