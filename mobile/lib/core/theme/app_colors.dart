import 'package:material_ui/material_ui.dart';

/// PlayZone dark-mode color palette defined in Phase 0.
class AppColors {
  AppColors._();

  // Surfaces
  static const Color background = Color(0xFF0A0B10);
  static const Color surface = Color(0xFF141622);
  static const Color surfaceElevated = Color(0xFF1E2132);
  static const Color border = Color(0xFF2A2E45);

  // Accents
  static const Color primary = Color(0xFF7C3AED);
  static const Color secondary = Color(0xFF3B82F6);

  // Text
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  // Status
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);

  // Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primary, secondary],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
