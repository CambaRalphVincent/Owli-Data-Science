import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AccessibilityPreferences extends ChangeNotifier {
  AccessibilityPreferences._();

  static final AccessibilityPreferences instance = AccessibilityPreferences._();

  static const String _textScaleKey = 'accessibility_text_scale';
  static const String _highContrastKey = 'accessibility_high_contrast';
  static const String _reducedMotionKey = 'accessibility_reduced_motion';

  double _textScale = 1.0;
  bool _highContrast = false;
  bool _reducedMotion = false;

  double get textScale => _textScale;
  bool get highContrast => _highContrast;
  bool get reducedMotion => _reducedMotion;

  Future<void> load() async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    _textScale = preferences.getDouble(_textScaleKey) ?? 1.0;
    _highContrast = preferences.getBool(_highContrastKey) ?? false;
    _reducedMotion = preferences.getBool(_reducedMotionKey) ?? false;
  }

  Future<void> setTextScale(double value) async {
    _textScale = value.clamp(0.9, 1.6);
    notifyListeners();
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setDouble(_textScaleKey, _textScale);
  }

  Future<void> setHighContrast(bool value) async {
    _highContrast = value;
    notifyListeners();
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_highContrastKey, value);
  }

  Future<void> setReducedMotion(bool value) async {
    _reducedMotion = value;
    notifyListeners();
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_reducedMotionKey, value);
  }
}
