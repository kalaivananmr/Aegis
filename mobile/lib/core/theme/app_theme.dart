import 'package:flutter/material.dart';

/// Per docs/07-ui-screens.md: "clean, trust-inducing, low-cognitive-load ...
/// calmer, bank-adjacent but warmer tone" - deliberately not a playful/
/// gamified consumer-budgeting-app palette, given the data sensitivity.
/// This is a starting point, not a final design-system pass (that's a
/// dedicated design-phase deliverable per docs/00-product-vision.md).
class AppTheme {
  static const _seedColor = Color(0xFF1F5F5B); // deep teal - calm, trust, not corporate-cold blue

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: _seedColor, brightness: Brightness.light);
    return ThemeData(useMaterial3: true, colorScheme: scheme);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(seedColor: _seedColor, brightness: Brightness.dark);
    return ThemeData(useMaterial3: true, colorScheme: scheme);
  }
}
