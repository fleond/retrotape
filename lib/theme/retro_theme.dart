import 'package:flutter/material.dart';

/// Shared visual palette supporting Dark (brushed charcoal + amber) and Light
/// (brushed silver/pearl + cobalt blue) skeuomorphic deck modes.
class RetroThemeColors {
  final bool isDark;
  final Color scaffoldBg;
  final Color chassisTop;
  final Color chassisMid;
  final Color chassisBottom;
  final Color chassisBorder;
  final Color surfaceCard;
  final Color surfaceInput;
  final Color surfaceBorder;
  final Color accent;
  final Color accentGlow;
  final Color secondaryAccent;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color iconColor;
  final Color vuSafeColor;
  final Color vuMidColor;
  final Color vuDangerColor;
  final Color legendStripBg;
  final Color legendStripText;

  const RetroThemeColors({
    required this.isDark,
    required this.scaffoldBg,
    required this.chassisTop,
    required this.chassisMid,
    required this.chassisBottom,
    required this.chassisBorder,
    required this.surfaceCard,
    required this.surfaceInput,
    required this.surfaceBorder,
    required this.accent,
    required this.accentGlow,
    required this.secondaryAccent,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.iconColor,
    required this.vuSafeColor,
    required this.vuMidColor,
    required this.vuDangerColor,
    required this.legendStripBg,
    required this.legendStripText,
  });

  static const dark = RetroThemeColors(
    isDark: true,
    scaffoldBg: Color(0xFF14181F),
    chassisTop: Color(0xFF282E38),
    chassisMid: Color(0xFF1F242D),
    chassisBottom: Color(0xFF171B22),
    chassisBorder: Color(0xFF3A414F),
    surfaceCard: Color(0xFF181C24),
    surfaceInput: Color(0xFF101319),
    surfaceBorder: Color(0xFF2E3442),
    accent: Color(0xFFFF9B1A),
    accentGlow: Color(0xFFFFB547),
    secondaryAccent: Color(0xFF28D17C),
    textPrimary: Color(0xFFF3F6FB),
    textSecondary: Color(0xFFAEB7C7),
    textMuted: Color(0xFF7B8597),
    iconColor: Color(0xFFDCE3EF),
    vuSafeColor: Color(0xFF66E633),
    vuMidColor: Color(0xFFFFB319),
    vuDangerColor: Color(0xFFE93B35),
    legendStripBg: Color(0xFFDADCD6),
    legendStripText: Color(0xFF1F2227),
  );

  static const light = RetroThemeColors(
    isDark: false,
    scaffoldBg: Color(0xFFE3E7EE),
    chassisTop: Color(0xFFF6F8FB),
    chassisMid: Color(0xFFECEFF4),
    chassisBottom: Color(0xFFDCE1EA),
    chassisBorder: Color(0xFFBDC5D2),
    surfaceCard: Color(0xFFF7F9FC),
    surfaceInput: Color(0xFFFFFFFF),
    surfaceBorder: Color(0xFFC8D0DC),
    accent: Color(0xFF1E73E8),
    accentGlow: Color(0xFF4C9AFF),
    secondaryAccent: Color(0xFF199E64),
    textPrimary: Color(0xFF18202C),
    textSecondary: Color(0xFF4E5B6E),
    textMuted: Color(0xFF7A879A),
    iconColor: Color(0xFF334155),
    vuSafeColor: Color(0xFF19A8F5),
    vuMidColor: Color(0xFFFFA81A),
    vuDangerColor: Color(0xFFE53935),
    legendStripBg: Color(0xFFECEEE8),
    legendStripText: Color(0xFF1B1E23),
  );

  static RetroThemeColors of(bool isDark) => isDark ? dark : light;
}
