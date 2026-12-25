import 'package:flutter/material.dart';

class CassetteSkin {
  final String id;
  final String name;
  final String subtitle;
  final String typeBadge;
  final String biasText;
  final Color shellPrimary;
  final Color shellSecondary;
  final Color shellBorder;
  final Color labelBackground;
  final Color labelAccent;
  final Color labelSecondaryAccent;
  final Color labelText;
  final Color windowBackground;
  final Color hubColor;
  final Color hubTeethColor;
  final Color tapeColor;
  final Color screwColor;
  final bool isTranslucent;
  final bool hasNeonGlow;

  const CassetteSkin({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.typeBadge,
    required this.biasText,
    required this.shellPrimary,
    required this.shellSecondary,
    required this.shellBorder,
    required this.labelBackground,
    required this.labelAccent,
    required this.labelSecondaryAccent,
    required this.labelText,
    required this.windowBackground,
    required this.hubColor,
    required this.hubTeethColor,
    required this.tapeColor,
    required this.screwColor,
    this.isTranslucent = false,
    this.hasNeonGlow = false,
  });

  static const List<CassetteSkin> presets = [
    CassetteSkin(
      id: 'tdk_classic',
      name: 'TDK D-90 Clásico',
      subtitle: 'Crema y rojo · 1982',
      typeBadge: 'D90',
      biasText: 'TYPE I · NORMAL BIAS 120µs',
      shellPrimary: Color(0xFF232226),
      shellSecondary: Color(0xFF17161A),
      shellBorder: Color(0xFF3E3D45),
      labelBackground: Color(0xFFF3EBD8),
      labelAccent: Color(0xFFC82829),
      labelSecondaryAccent: Color(0xFF222222),
      labelText: Color(0xFF1A1918),
      windowBackground: Color(0xFF101014),
      hubColor: Color(0xFFF0EDE4),
      hubTeethColor: Color(0xFF242428),
      tapeColor: Color(0xFF361F18),
      screwColor: Color(0xFF9EA2AB),
    ),
    CassetteSkin(
      id: 'maxell_chrome',
      name: 'Maxell XL-II Cromado',
      subtitle: 'Negro y oro metálico · 1986',
      typeBadge: 'XLII-90',
      biasText: 'HIGH BIAS CrO2 · 70µs EQ',
      shellPrimary: Color(0xFF18191E),
      shellSecondary: Color(0xFF0E0F12),
      shellBorder: Color(0xFF5D533C),
      labelBackground: Color(0xFF1E1E22),
      labelAccent: Color(0xFFD6A84E),
      labelSecondaryAccent: Color(0xFF8C6A29),
      labelText: Color(0xFFF6E7C1),
      windowBackground: Color(0xFF09090C),
      hubColor: Color(0xFFD6A84E),
      hubTeethColor: Color(0xFF1C1A15),
      tapeColor: Color(0xFF211C1B),
      screwColor: Color(0xFFC7A455),
    ),
    CassetteSkin(
      id: 'clear_smoke',
      name: 'Clear Smoke \'90s',
      subtitle: 'Acrílico ahumado transparente',
      typeBadge: 'C-60',
      biasText: 'LOW NOISE · HIGH OUTPUT',
      shellPrimary: Color(0xAA3A424D),
      shellSecondary: Color(0xBB1E242B),
      shellBorder: Color(0xCC8A96A6),
      labelBackground: Color(0xDD252B33),
      labelAccent: Color(0xFF42C4A8),
      labelSecondaryAccent: Color(0xFFE59B38),
      labelText: Color(0xFFECF3F8),
      windowBackground: Color(0x8814191F),
      hubColor: Color(0xFFEBEFF5),
      hubTeethColor: Color(0xFF2C3540),
      tapeColor: Color(0xFF2E1B16),
      screwColor: Color(0xFFC68A55),
      isTranslucent: true,
    ),
    CassetteSkin(
      id: 'synthwave_neon',
      name: 'Synthwave Neón \'84',
      subtitle: 'Edición nocturna magenta y cian',
      typeBadge: 'FX-90',
      biasText: 'STEREO HI-FI · CHROME EDITION',
      shellPrimary: Color(0xFF1B1233),
      shellSecondary: Color(0xFF100A21),
      shellBorder: Color(0xFF6B3AA8),
      labelBackground: Color(0xFF231642),
      labelAccent: Color(0xFFFF2E93),
      labelSecondaryAccent: Color(0xFF00E5FF),
      labelText: Color(0xFFF9F2FF),
      windowBackground: Color(0xFF0A0614),
      hubColor: Color(0xFF00E5FF),
      hubTeethColor: Color(0xFF1E0F36),
      tapeColor: Color(0xFF2B1238),
      screwColor: Color(0xFFFF66B2),
      hasNeonGlow: true,
    ),
  ];

  static CassetteSkin byId(String id) {
    return presets.firstWhere(
      (skin) => skin.id == id,
      orElse: () => presets.first,
    );
  }
}
