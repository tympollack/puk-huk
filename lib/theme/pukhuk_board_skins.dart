import 'package:flutter/material.dart';

/// Purely visual theme preset for the shuffleboard table and pucks.
///
/// Competitive fairness invariant: skins NEVER alter physics friction,
/// restitution, damping, puck mass, or collision bounds.
class PukHukBoardSkin {
  final String id;
  final String displayName;
  final String description;
  final List<Color> plankColors;
  final Color grainColor;
  final Color seamColor;
  final List<Color> gutterColors;
  final Color foulLineColor;
  final Color zone1Color;
  final Color zone2Color;
  final Color zone3Color;
  final Color hangerColor;
  final Color player1PuckColor;
  final Color player2PuckColor;
  final Color glossHighlightColor;

  const PukHukBoardSkin({
    required this.id,
    required this.displayName,
    required this.description,
    required this.plankColors,
    required this.grainColor,
    required this.seamColor,
    required this.gutterColors,
    required this.foulLineColor,
    required this.zone1Color,
    required this.zone2Color,
    required this.zone3Color,
    required this.hangerColor,
    required this.player1PuckColor,
    required this.player2PuckColor,
    required this.glossHighlightColor,
  });
}

class PukHukPuckSkin {
  final String id;
  final String displayName;
  final Color primaryAccent;
  final Color casingLight;
  final Color casingDark;

  const PukHukPuckSkin({
    required this.id,
    required this.displayName,
    required this.primaryAccent,
    required this.casingLight,
    required this.casingDark,
  });
}

abstract final class PukHukBoardSkins {
  static const PukHukBoardSkin classicMaple = PukHukBoardSkin(
    id: 'classic_maple',
    displayName: 'Classic Maple',
    description: 'Traditional lacquered hardwood planks with brass inlay lines.',
    plankColors: [
      Color(0xFFE2A654),
      Color(0xFFDA9C48),
      Color(0xFFE7B060),
      Color(0xFFD49742),
      Color(0xFFDC9E4D),
    ],
    grainColor: Color(0x38B37328),
    seamColor: Color(0x73633D14),
    gutterColors: [Color(0xFF120E0C), Color(0xFF221A16), Color(0xFF120E0C)],
    foulLineColor: Color(0xFF5D4037),
    zone1Color: Color(0xFF2E7D32),
    zone2Color: Color(0xFF1565C0),
    zone3Color: Color(0xFFE65100),
    hangerColor: Color(0xFFFFD740),
    player1PuckColor: Color(0xFF00E5FF),
    player2PuckColor: Color(0xFFFF6D00),
    glossHighlightColor: Color(0x24FFFFFF),
  );

  static const PukHukBoardSkin cyberNeon = PukHukBoardSkin(
    id: 'cyber_neon',
    displayName: 'Cyber Neon',
    description: 'SunShade carbon deck with glowing cyan, magenta, and amber strips.',
    plankColors: [
      Color(0xFF0B1324),
      Color(0xFF0F1930),
      Color(0xFF121E38),
      Color(0xFF0F1930),
      Color(0xFF0B1324),
    ],
    grainColor: Color(0x2600E5FF),
    seamColor: Color(0x5500E5FF),
    gutterColors: [Color(0xFF05070D), Color(0xFF111827), Color(0xFF05070D)],
    foulLineColor: Color(0xFF8B949E),
    zone1Color: Color(0xFF00E5FF),
    zone2Color: Color(0xFF7C4DFF),
    zone3Color: Color(0xFFFF2A85),
    hangerColor: Color(0xFFFFD700),
    player1PuckColor: Color(0xFF00E5FF),
    player2PuckColor: Color(0xFFFF2A85),
    glossHighlightColor: Color(0x1F00E5FF),
  );

  static const PukHukBoardSkin alpineIce = PukHukBoardSkin(
    id: 'alpine_ice',
    displayName: 'Alpine Ice',
    description: 'Frosted glacial slate surface with high-contrast curling bands.',
    plankColors: [
      Color(0xFFD6E9F5),
      Color(0xFFCDE2F0),
      Color(0xFFE0F0FA),
      Color(0xFFCDE2F0),
      Color(0xFFD6E9F5),
    ],
    grainColor: Color(0x3364B5F6),
    seamColor: Color(0x554A7C9B),
    gutterColors: [Color(0xFF10202C), Color(0xFF1E3547), Color(0xFF10202C)],
    foulLineColor: Color(0xFF1E3A5F),
    zone1Color: Color(0xFF0288D1),
    zone2Color: Color(0xFF00838F),
    zone3Color: Color(0xFFD84315),
    hangerColor: Color(0xFFFFAB00),
    player1PuckColor: Color(0xFF0069C0),
    player2PuckColor: Color(0xFFE64A19),
    glossHighlightColor: Color(0x33FFFFFF),
  );

  static const List<PukHukBoardSkin> all = [
    classicMaple,
    cyberNeon,
    alpineIce,
  ];

  static const List<PukHukPuckSkin> puckSkins = [
    PukHukPuckSkin(
      id: 'classic',
      displayName: 'Classic Chrome',
      primaryAccent: Color(0xFF00E5FF),
      casingLight: Color(0xFF6B7785),
      casingDark: Color(0xFF0E131A),
    ),
    PukHukPuckSkin(
      id: 'cyber_neon',
      displayName: 'Cyber Neon',
      primaryAccent: Color(0xFFFF2A85),
      casingLight: Color(0xFF283593),
      casingDark: Color(0xFF070B14),
    ),
    PukHukPuckSkin(
      id: 'alpine_ice',
      displayName: 'Alpine Frost',
      primaryAccent: Color(0xFF80D8FF),
      casingLight: Color(0xFFB3E5FC),
      casingDark: Color(0xFF102A43),
    ),
    PukHukPuckSkin(
      id: 'gold',
      displayName: 'Tournament Gold',
      primaryAccent: Color(0xFFFFD700),
      casingLight: Color(0xFFFFE082),
      casingDark: Color(0xFF4E342E),
    ),
    PukHukPuckSkin(
      id: 'obsidian',
      displayName: 'Obsidian Edge',
      primaryAccent: Color(0xFF00C853),
      casingLight: Color(0xFF37474F),
      casingDark: Color(0xFF000000),
    ),
  ];

  /// Resolves a board skin ID (supporting legacy `'maple'` and `'cyberpunk'` aliases).
  static PukHukBoardSkin byId(String? id) {
    switch (id) {
      case 'cyber_neon':
      case 'cyberpunk':
        return cyberNeon;
      case 'alpine_ice':
        return alpineIce;
      case 'classic_maple':
      case 'maple':
      default:
        return classicMaple;
    }
  }

  static PukHukPuckSkin puckById(String? id) {
    return puckSkins.firstWhere(
      (s) => s.id == id,
      orElse: () => puckSkins.first,
    );
  }
}
