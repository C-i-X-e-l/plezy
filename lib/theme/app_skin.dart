import 'package:flutter/material.dart';

import 'mono_theme.dart';

/// Visual skin presets that modernize Plezy's surfaces, sidebar, focus accents,
/// and video player OSD overlay.
enum AppSkin { classic, ambientChroma, cinemaNoir, neonHorizon, liquidGlass, solaris }

/// Active navigation indicator style in the left sidebar.
enum SidebarActiveStyle { classic, glassOrb, goldLeftBar, neonGradientPill, amberPill, solarisGradientPill }

/// Transport & chrome button style in the video player OSD.
enum OsdButtonStyle { classic, glass, noir, neon, chroma, solaris }

/// Poster cover art size shown on the video player overlay & Now Playing info card.
enum OverlayCoverArtSize {
  off,
  small,
  medium,
  large;

  double get width => switch (this) {
    OverlayCoverArtSize.off => 0,
    OverlayCoverArtSize.small => 56,
    OverlayCoverArtSize.medium => 84,
    OverlayCoverArtSize.large => 116,
  };

  double get height => switch (this) {
    OverlayCoverArtSize.off => 0,
    OverlayCoverArtSize.small => 84,
    OverlayCoverArtSize.medium => 126,
    OverlayCoverArtSize.large => 174,
  };
}

/// Complete visual specification for an [AppSkin].
@immutable
class AppSkinSpec {
  final AppSkin skin;

  /// Optional palette override when this skin is active. Null for [AppSkin.classic],
  /// which preserves the user's selected ThemeMode palette untouched.
  final MonoPalette? palette;

  /// Corner radius for poster cards (feeds MonoTokens.radiusSm).
  final double cardRadius;

  /// Corner radius for floating panels and cards.
  final double panelRadius;

  /// Gradient border & multi-tone glow colors for focused poster cards.
  final List<Color> focusGradientColors;
  final Color focusGlowPrimary;
  final Color focusGlowSecondary;
  final double focusBorderWidth;

  /// Floating rounded left navigation rail geometry & styling.
  final bool floatingSidebar;
  final EdgeInsets sidebarMargin;
  final double sidebarCollapsedRadius;
  final double sidebarExpandedRadius;
  final bool glassSidebar;
  final double sidebarBlurSigma;
  final Color? sidebarSurfaceColor;
  final Color? sidebarSurfaceEndColor;
  final Color? sidebarBorderColor;
  final SidebarActiveStyle sidebarActiveStyle;

  /// Video player OSD container, scrubber, and button styling.
  final bool floatingOsd;
  final bool compactTopPill;
  final bool blurOsd;
  final double osdBlurSigma;
  final double osdPanelRadius;
  final Color osdSurfaceColor;
  final Color? osdSurfaceEndColor;
  final Color? osdBorderColor;
  final Color osdAccentColor;
  final Color? osdSecondaryAccentColor;
  final List<Color> timelineGradientColors;
  final Color timelineThumbColor;
  final Color timelineThumbGlowColor;
  final double timelineTrackHeight;
  final OsdButtonStyle osdButtonStyle;

  /// Material Symbols variable-font styling for icons in sidebar & video OSD.
  final double iconFillIdle;
  final double iconFillActive;
  final double iconWeightIdle;
  final double iconWeightActive;

  const AppSkinSpec({
    required this.skin,
    this.palette,
    this.cardRadius = 8,
    required this.panelRadius,
    this.focusGradientColors = const [Colors.white, Colors.white],
    this.focusGlowPrimary = Colors.white,
    this.focusGlowSecondary = Colors.white,
    this.focusBorderWidth = 2.5,
    this.floatingSidebar = false,
    this.sidebarMargin = EdgeInsets.zero,
    this.sidebarCollapsedRadius = 0,
    this.sidebarExpandedRadius = 20,
    this.glassSidebar = false,
    this.sidebarBlurSigma = 0,
    this.sidebarSurfaceColor,
    this.sidebarSurfaceEndColor,
    this.sidebarBorderColor,
    this.sidebarActiveStyle = SidebarActiveStyle.classic,
    this.floatingOsd = false,
    this.compactTopPill = false,
    this.blurOsd = false,
    this.osdBlurSigma = 0,
    this.osdPanelRadius = 16,
    this.osdSurfaceColor = const Color(0xCC0D0E12),
    this.osdSurfaceEndColor,
    this.osdBorderColor,
    this.osdAccentColor = Colors.white,
    this.osdSecondaryAccentColor,
    this.timelineGradientColors = const [Colors.white, Colors.white],
    this.timelineThumbColor = Colors.white,
    this.timelineThumbGlowColor = Colors.white,
    this.timelineTrackHeight = 8,
    this.osdButtonStyle = OsdButtonStyle.classic,
    this.iconFillIdle = 1,
    this.iconFillActive = 1,
    this.iconWeightIdle = 700,
    this.iconWeightActive = 700,
  });

  bool get isClassic => skin == AppSkin.classic;

  static const MonoPalette liquidGlassPalette = MonoPalette(
    bg: Color(0xFF0A0D13),
    surface: Color(0xFF141A24),
    outline: Color(0x38FFFFFF),
    text: Color(0xFFF6F8FC),
    textMuted: Color(0xB0E6ECF5),
    accent: Color(0xFFFFFFFF),
  );

  static const MonoPalette cinemaNoirPalette = MonoPalette(
    bg: Color(0xFF000000),
    surface: Color(0xFF0A0A0C),
    outline: Color(0x30E5A00D),
    text: Color(0xFFF7F4EE),
    textMuted: Color(0xA3F7F4EE),
    accent: Color(0xFFE5A00D),
  );

  static const MonoPalette neonHorizonPalette = MonoPalette(
    bg: Color(0xFF0B0812),
    surface: Color(0xFF150F22),
    outline: Color(0x3BFF6F4A),
    text: Color(0xFFFCF3F7),
    textMuted: Color(0xADEAD6E4),
    accent: Color(0xFFFF6F4A),
  );

  static const MonoPalette ambientChromaPalette = MonoPalette(
    bg: Color(0xFF0A161D),
    surface: Color(0xFF132530),
    outline: Color(0x3870C4D4),
    text: Color(0xFFF1F7FA),
    textMuted: Color(0xADD0E4EC),
    accent: Color(0xFFF0A442),
  );

  static const MonoPalette solarisPalette = MonoPalette(
    bg: Color(0xFF0A161D),
    surface: Color(0xFF132530),
    outline: Color(0x3DF0A442),
    text: Color(0xFFF1F7FA),
    textMuted: Color(0xADD0E4EC),
    accent: Color(0xFF4DD0C5),
  );

  static const classic = AppSkinSpec(
    skin: AppSkin.classic,
    cardRadius: 8,
    panelRadius: 12,
    focusGradientColors: [Colors.white, Colors.white],
    focusGlowPrimary: Colors.white,
    focusGlowSecondary: Colors.white,
    focusBorderWidth: 2.5,
    floatingSidebar: false,
    sidebarActiveStyle: SidebarActiveStyle.classic,
    floatingOsd: false,
    osdSurfaceColor: Color(0x00000000),
    osdAccentColor: Colors.white,
    timelineGradientColors: [Colors.white, Colors.white],
    timelineThumbColor: Colors.white,
    timelineThumbGlowColor: Colors.white,
    timelineTrackHeight: 8,
    osdButtonStyle: OsdButtonStyle.classic,
  );

  static const liquidGlass = AppSkinSpec(
    skin: AppSkin.liquidGlass,
    palette: liquidGlassPalette,
    cardRadius: 14,
    panelRadius: 24,
    focusGradientColors: [Color(0xFFFFFFFF), Color(0xFFCDE2FF)],
    focusGlowPrimary: Color(0xFFFFFFFF),
    focusGlowSecondary: Color(0xFF9AC8FF),
    focusBorderWidth: 3.0,
    floatingSidebar: true,
    sidebarMargin: EdgeInsets.fromLTRB(10, 20, 4, 20),
    sidebarCollapsedRadius: 34,
    sidebarExpandedRadius: 28,
    glassSidebar: true,
    sidebarBlurSigma: 22,
    sidebarSurfaceColor: Color(0x78232A38),
    sidebarSurfaceEndColor: Color(0x5A121620),
    sidebarBorderColor: Color(0x5CFFFFFF),
    sidebarActiveStyle: SidebarActiveStyle.glassOrb,
    floatingOsd: true,
    compactTopPill: true,
    blurOsd: true,
    osdBlurSigma: 24,
    osdPanelRadius: 32,
    osdSurfaceColor: Color(0x88202634),
    osdSurfaceEndColor: Color(0x7010141D),
    osdBorderColor: Color(0x52FFFFFF),
    osdAccentColor: Color(0xFFFFFFFF),
    osdSecondaryAccentColor: Color(0xFFB8D8FF),
    timelineGradientColors: [Color(0xFFFFFFFF), Color(0xFFD6E9FF)],
    timelineThumbColor: Color(0xFFFFFFFF),
    timelineThumbGlowColor: Color(0xFFFFFFFF),
    timelineTrackHeight: 6,
    osdButtonStyle: OsdButtonStyle.glass,
    iconFillIdle: 0,
    iconFillActive: 1,
    iconWeightIdle: 300,
    iconWeightActive: 500,
  );

  static const cinemaNoir = AppSkinSpec(
    skin: AppSkin.cinemaNoir,
    palette: cinemaNoirPalette,
    cardRadius: 8,
    panelRadius: 10,
    focusGradientColors: [Color(0xFFFFD35A), Color(0xFFC78008)],
    focusGlowPrimary: Color(0xFFF5B82E),
    focusGlowSecondary: Color(0xFFC77E06),
    focusBorderWidth: 2.8,
    floatingSidebar: false,
    sidebarMargin: EdgeInsets.zero,
    sidebarCollapsedRadius: 0,
    sidebarExpandedRadius: 0,
    glassSidebar: false,
    sidebarSurfaceColor: Color(0xF2060608),
    sidebarSurfaceEndColor: Color(0xF5020203),
    sidebarBorderColor: Color(0x36E5A00D),
    sidebarActiveStyle: SidebarActiveStyle.goldLeftBar,
    floatingOsd: false,
    compactTopPill: false,
    blurOsd: false,
    osdPanelRadius: 10,
    osdSurfaceColor: Color(0xD9050507),
    osdSurfaceEndColor: Color(0xF2020203),
    osdBorderColor: Color(0x45E5A00D),
    osdAccentColor: Color(0xFFE5A00D),
    osdSecondaryAccentColor: Color(0xFFFFD260),
    timelineGradientColors: [Color(0xFFC68107), Color(0xFFFFD257)],
    timelineThumbColor: Color(0xFFFFD566),
    timelineThumbGlowColor: Color(0xFFE5A00D),
    timelineTrackHeight: 9,
    osdButtonStyle: OsdButtonStyle.noir,
    iconFillIdle: 0,
    iconFillActive: 1,
    iconWeightIdle: 250,
    iconWeightActive: 500,
  );

  static const neonHorizon = AppSkinSpec(
    skin: AppSkin.neonHorizon,
    palette: neonHorizonPalette,
    cardRadius: 14,
    panelRadius: 22,
    focusGradientColors: [Color(0xFFFF7A45), Color(0xFFFF2F7A)],
    focusGlowPrimary: Color(0xFFFF6F4A),
    focusGlowSecondary: Color(0xFFFF2F7A),
    focusBorderWidth: 3.0,
    floatingSidebar: true,
    sidebarMargin: EdgeInsets.fromLTRB(10, 16, 4, 16),
    sidebarCollapsedRadius: 22,
    sidebarExpandedRadius: 24,
    glassSidebar: true,
    sidebarBlurSigma: 18,
    sidebarSurfaceColor: Color(0xC0191128),
    sidebarSurfaceEndColor: Color(0xB00E0A19),
    sidebarBorderColor: Color(0x4DFF6F4A),
    sidebarActiveStyle: SidebarActiveStyle.neonGradientPill,
    floatingOsd: true,
    compactTopPill: true,
    blurOsd: true,
    osdBlurSigma: 18,
    osdPanelRadius: 24,
    osdSurfaceColor: Color(0xC8171026),
    osdSurfaceEndColor: Color(0xBD0D0917),
    osdBorderColor: Color(0x54FF6F4A),
    osdAccentColor: Color(0xFFFF6F4A),
    osdSecondaryAccentColor: Color(0xFFFF2F7A),
    timelineGradientColors: [Color(0xFFFF8C42), Color(0xFFFF2F7A)],
    timelineThumbColor: Color(0xFFFF4D82),
    timelineThumbGlowColor: Color(0xFFFF2F7A),
    timelineTrackHeight: 7,
    osdButtonStyle: OsdButtonStyle.neon,
    iconFillIdle: 0,
    iconFillActive: 1,
    iconWeightIdle: 300,
    iconWeightActive: 600,
  );

  static const ambientChroma = AppSkinSpec(
    skin: AppSkin.ambientChroma,
    palette: ambientChromaPalette,
    cardRadius: 18,
    panelRadius: 26,
    focusGradientColors: [Color(0xFFFFB74D), Color(0xFF4DD0C5)],
    focusGlowPrimary: Color(0xFFFFB74D),
    focusGlowSecondary: Color(0xFF4DD0C5),
    focusBorderWidth: 3.0,
    floatingSidebar: true,
    sidebarMargin: EdgeInsets.fromLTRB(10, 16, 4, 16),
    sidebarCollapsedRadius: 24,
    sidebarExpandedRadius: 24,
    glassSidebar: false,
    sidebarSurfaceColor: Color(0xEA142732),
    sidebarSurfaceEndColor: Color(0xE00D1B24),
    sidebarBorderColor: Color(0x4570C4D4),
    sidebarActiveStyle: SidebarActiveStyle.amberPill,
    floatingOsd: true,
    compactTopPill: false,
    blurOsd: false,
    osdPanelRadius: 26,
    osdSurfaceColor: Color(0xE6142834),
    osdSurfaceEndColor: Color(0xDC0E1D27),
    osdBorderColor: Color(0x407CC7D6),
    osdAccentColor: Color(0xFFF0A442),
    osdSecondaryAccentColor: Color(0xFF4DD0C5),
    timelineGradientColors: [Color(0xFFE08E2C), Color(0xFFFFCA6B)],
    timelineThumbColor: Color(0xFFFFBE55),
    timelineThumbGlowColor: Color(0xFFF0A442),
    timelineTrackHeight: 9,
    osdButtonStyle: OsdButtonStyle.chroma,
    iconFillIdle: 0,
    iconFillActive: 1,
    iconWeightIdle: 400,
    iconWeightActive: 600,
  );

  static const solaris = AppSkinSpec(
    skin: AppSkin.solaris,
    palette: solarisPalette,
    cardRadius: 14,
    panelRadius: 22,
    focusGradientColors: [Color(0xFF4DD0C5), Color(0xFFFFB74D)],
    focusGlowPrimary: Color(0xFF4DD0C5),
    focusGlowSecondary: Color(0xFFFFB74D),
    focusBorderWidth: 3.0,
    floatingSidebar: true,
    sidebarMargin: EdgeInsets.fromLTRB(10, 16, 4, 16),
    sidebarCollapsedRadius: 22,
    sidebarExpandedRadius: 24,
    glassSidebar: true,
    sidebarBlurSigma: 18,
    sidebarSurfaceColor: Color(0xBD132834),
    sidebarSurfaceEndColor: Color(0xAE0A1821),
    sidebarBorderColor: Color(0x5AF0A442),
    sidebarActiveStyle: SidebarActiveStyle.solarisGradientPill,
    floatingOsd: true,
    compactTopPill: true,
    blurOsd: true,
    osdBlurSigma: 18,
    osdPanelRadius: 24,
    osdSurfaceColor: Color(0xC4132834),
    osdSurfaceEndColor: Color(0xB80A1821),
    osdBorderColor: Color(0x5EF0A442),
    osdAccentColor: Color(0xFF4DD0C5),
    osdSecondaryAccentColor: Color(0xFFF0A442),
    timelineGradientColors: [Color(0xFF4DD0C5), Color(0xFFFFB74D)],
    timelineThumbColor: Color(0xFFFFD27A),
    timelineThumbGlowColor: Color(0xFFF0A442),
    timelineTrackHeight: 8,
    osdButtonStyle: OsdButtonStyle.solaris,
    iconFillIdle: 0,
    iconFillActive: 1,
    iconWeightIdle: 300,
    iconWeightActive: 600,
  );

  static AppSkinSpec of(AppSkin skin) => switch (skin) {
    AppSkin.classic => classic,
    AppSkin.liquidGlass => liquidGlass,
    AppSkin.cinemaNoir => cinemaNoir,
    AppSkin.neonHorizon => neonHorizon,
    AppSkin.ambientChroma => ambientChroma,
    AppSkin.solaris => solaris,
  };
}
