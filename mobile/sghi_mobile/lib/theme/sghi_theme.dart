import 'package:flutter/material.dart';

/// Tokens alignés sur `frontend/src/style.css` — même marque, rendu Material.
class SghiTheme {
  SghiTheme._();

  static const Color ink = Color(0xFF0F1F1C);
  static const Color inkMuted = Color(0xFF4A5F5A);
  static const Color teal = Color(0xFF0D5C52);
  static const Color tealLight = Color(0xFF14A892);
  static const Color tealSoft = Color(0xFFE6F5F2);
  static const Color cream = Color(0xFFFAF8F4);
  static const Color sand = Color(0xFFF0EBE3);
  static const Color border = Color(0xFFE2DCD2);
  static const Color copper = Color(0xFFC4784A);

  static BoxDecoration cardDecoration = BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: border),
    boxShadow: [
      BoxShadow(
        color: ink.withValues(alpha: 0.06),
        blurRadius: 12,
        offset: const Offset(0, 4),
      ),
    ],
  );
}
