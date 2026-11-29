import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/settings_service.dart';
import '../theme/app_skin.dart';
import 'focus_glow_overlay.dart';
import 'focus_theme.dart';

/// Exposes the focus state of an enclosing focus wrapper to a descendant
/// [CardFocusBorder] that draws the focus border itself.
class CardFocusScope extends InheritedWidget {
  const CardFocusScope({super.key, required this.showFocus, bool? showGlow, required super.child})
    : showGlow = showGlow ?? showFocus;

  /// Whether the enclosing wrapper currently shows focus visuals
  /// (focused while in keyboard/d-pad input mode).
  final bool showFocus;

  /// Whether the enclosing wrapper allows the outer focus glow (e.g. gated off
  /// while a TV rail vertical scroll is animating).
  final bool showGlow;

  /// Null when no delegating wrapper is above (touch mode skips the focus
  /// wrappers entirely) — [CardFocusBorder] then renders its child bare.
  static bool? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<CardFocusScope>()?.showFocus;

  static CardFocusScope? maybeScopeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CardFocusScope>();

  @override
  bool updateShouldNotify(CardFocusScope oldWidget) =>
      showFocus != oldWidget.showFocus || showGlow != oldWidget.showGlow;
}

/// Draws the focus border (and modern-skin gradient border + multi-tone glow)
/// around its child based on the enclosing [CardFocusScope].
class CardFocusBorder extends StatelessWidget {
  const CardFocusBorder({
    super.key,
    this.borderRadius = FocusTheme.defaultBorderRadius,
    this.borderRadii,
    this.strokeAlign = BorderSide.strokeAlignOutside,
    required this.child,
  });

  final double borderRadius;

  /// Per-corner radii; overrides [borderRadius] when set (M3E grouped cards).
  final BorderRadius? borderRadii;

  final double strokeAlign;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scope = CardFocusScope.maybeScopeOf(context);
    if (scope == null) return child;
    final showFocus = scope.showFocus;
    final skin = AppSkinSpec.of(SettingsService.instanceOrNull?.read(SettingsService.appSkin) ?? AppSkin.classic);

    if (skin.isClassic) {
      return AnimatedContainer(
        duration: FocusTheme.getAnimationDuration(context),
        curve: Curves.easeOutCubic,
        foregroundDecoration: FocusTheme.focusDecoration(
          context,
          isFocused: showFocus,
          borderRadius: borderRadius,
          radii: borderRadii,
          borderStrokeAlign: strokeAlign,
        ),
        child: child,
      );
    }

    final effectiveRadius = borderRadii ?? BorderRadius.circular(borderRadius);
    final bordered = CustomPaint(
      foregroundPainter: showFocus
          ? _GradientFocusBorderPainter(
              borderRadius: effectiveRadius,
              colors: skin.focusGradientColors,
              strokeWidth: skin.focusBorderWidth,
              strokeAlign: strokeAlign,
            )
          : null,
      child: child,
    );

    return FocusGlowOverlay(
      isFocused: scope.showGlow,
      borderRadius: borderRadius,
      color: skin.focusGlowPrimary,
      secondaryColor: skin.focusGlowSecondary,
      useSkinIntensity: true,
      child: bordered,
    );
  }
}

class _GradientFocusBorderPainter extends CustomPainter {
  const _GradientFocusBorderPainter({
    required this.borderRadius,
    required this.colors,
    required this.strokeWidth,
    required this.strokeAlign,
  });

  final BorderRadius borderRadius;
  final List<Color> colors;
  final double strokeWidth;
  final double strokeAlign;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final inflate = strokeWidth * (strokeAlign + 1) / 2 - strokeWidth / 2;
    final rect = (Offset.zero & size).inflate(inflate);
    final rrect = borderRadius.toRRect(rect);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_GradientFocusBorderPainter oldDelegate) =>
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.strokeAlign != strokeAlign ||
      !listEquals(oldDelegate.colors, colors);
}
