import 'package:flutter/material.dart';

import '../../../focus/card_focus_scope.dart';
import '../../../focus/focus_theme.dart';
import '../../../services/settings_service.dart';
import '../../../theme/app_skin.dart';

/// Focus and skin chrome for a player control button sitting on video.
///
/// Adapts shape, gradient/tonal fill, and focus glow to the active [AppSkinSpec]:
/// - Classic: solid white disc on focus with inverted icon.
/// - Liquid Glass: subtle translucent glass pill on Play/Pause, luminous white orb on focus.
/// - Cinema Noir: crisp minimal icons with warm cinema-gold focus disc.
/// - Neon Horizon: glowing coral-to-magenta gradient Play/Pause orb, neon focus discs.
/// - Ambient Chroma: chunky warm-amber squircle Play/Pause + translucent teal tonal squircle pills.
class PlayerFocusDisc extends StatelessWidget {
  const PlayerFocusDisc({
    super.key,
    required this.iconColor,
    this.isActive = false,
    this.isPrimaryHero = false,
    this.borderRadius,
    required this.builder,
  });

  /// Idle icon colour. Its alpha is preserved when focused so a dimmed
  /// (unavailable) control stays visibly dimmed on the disc.
  final Color iconColor;

  /// Whether the control represents an engaged state (amber icon when idle).
  final bool isActive;

  /// Whether this is the primary Play/Pause hero transport control.
  final bool isPrimaryHero;

  /// Rounds a rectangular fill instead of the default disc, for a labelled
  /// control that is wider than it is tall.
  final BorderRadius? borderRadius;

  final Widget Function(BuildContext context, Color iconColor) builder;

  static const Color _fill = Colors.white;
  static const Color _activeFill = Colors.amber;

  @override
  Widget build(BuildContext context) {
    final showFocus = CardFocusScope.maybeOf(context) ?? false;
    final skin = AppSkinSpec.of(SettingsService.instanceOrNull?.read(SettingsService.appSkin) ?? AppSkin.classic);

    if (skin.isClassic) {
      return AnimatedContainer(
        duration: FocusTheme.getAnimationDuration(context),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          shape: borderRadius == null ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: borderRadius,
          color: showFocus ? (isActive ? _activeFill : _fill) : Colors.transparent,
          boxShadow: showFocus ? const [playerFocusShadow] : const [],
        ),
        child: builder(context, showFocus ? Colors.black.withValues(alpha: iconColor.a) : iconColor),
      );
    }

    final decoration = _buildSkinnedDecoration(skin, showFocus: showFocus);
    final effectiveIconColor = _resolveSkinnedIconColor(skin, showFocus: showFocus);
    final EdgeInsets? margin = switch (skin.osdButtonStyle) {
      OsdButtonStyle.chroma => const EdgeInsets.symmetric(horizontal: 3),
      OsdButtonStyle.solaris => EdgeInsets.symmetric(horizontal: isPrimaryHero ? 5 : 3),
      OsdButtonStyle.glass => EdgeInsets.symmetric(horizontal: isPrimaryHero ? 5 : 2.5),
      OsdButtonStyle.noir => EdgeInsets.symmetric(horizontal: isPrimaryHero ? 5 : 2.5),
      OsdButtonStyle.neon => EdgeInsets.symmetric(horizontal: isPrimaryHero ? 6 : 2.5),
      OsdButtonStyle.classic => null,
    };

    return AnimatedContainer(
      duration: FocusTheme.getAnimationDuration(context),
      curve: Curves.easeOutCubic,
      margin: margin,
      decoration: decoration,
      child: builder(context, effectiveIconColor),
    );
  }

  BoxDecoration _buildSkinnedDecoration(AppSkinSpec skin, {required bool showFocus}) {
    final isLabelled = borderRadius != null;
    switch (skin.osdButtonStyle) {
      case OsdButtonStyle.classic:
        return BoxDecoration(
          shape: isLabelled ? BoxShape.rectangle : BoxShape.circle,
          borderRadius: borderRadius,
          color: showFocus ? (isActive ? _activeFill : _fill) : Colors.transparent,
          boxShadow: showFocus ? const [playerFocusShadow] : const [],
        );

      case OsdButtonStyle.glass:
        if (showFocus) {
          return BoxDecoration(
            shape: isLabelled ? BoxShape.rectangle : BoxShape.circle,
            borderRadius: borderRadius,
            color: isActive ? _activeFill : Colors.white,
            boxShadow: [BoxShadow(color: Colors.white.withValues(alpha: 0.62), blurRadius: 16, spreadRadius: 1)],
          );
        }
        if (isPrimaryHero) {
          return BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.45), width: 1.2),
            boxShadow: [BoxShadow(color: Colors.white.withValues(alpha: 0.16), blurRadius: 12)],
          );
        }
        return BoxDecoration(
          shape: isLabelled ? BoxShape.rectangle : BoxShape.circle,
          borderRadius: borderRadius,
          color: Colors.white.withValues(alpha: 0.10),
          border: Border.all(color: Colors.white.withValues(alpha: 0.24), width: 0.9),
        );

      case OsdButtonStyle.noir:
        if (showFocus) {
          return BoxDecoration(
            shape: isLabelled ? BoxShape.rectangle : BoxShape.circle,
            borderRadius: borderRadius,
            color: skin.osdAccentColor,
            boxShadow: [BoxShadow(color: skin.osdAccentColor.withValues(alpha: 0.58), blurRadius: 16, spreadRadius: 1)],
          );
        }
        if (isPrimaryHero) {
          return BoxDecoration(
            shape: BoxShape.circle,
            color: skin.osdAccentColor.withValues(alpha: 0.16),
            border: Border.all(color: skin.osdAccentColor.withValues(alpha: 0.72), width: 1.3),
          );
        }
        return BoxDecoration(
          shape: isLabelled ? BoxShape.rectangle : BoxShape.circle,
          borderRadius: borderRadius,
          color: const Color(0x66000000),
          border: Border.all(color: skin.osdAccentColor.withValues(alpha: 0.30), width: 0.9),
        );

      case OsdButtonStyle.neon:
        if (isPrimaryHero) {
          return BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFF7A45), Color(0xFFFF2F7A)],
            ),
            border: showFocus ? Border.all(color: Colors.white, width: 2.2) : null,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF3D6E).withValues(alpha: showFocus ? 0.80 : 0.58),
                blurRadius: showFocus ? 22 : 16,
                spreadRadius: showFocus ? 2 : 1,
              ),
            ],
          );
        }
        if (showFocus) {
          return BoxDecoration(
            shape: isLabelled ? BoxShape.rectangle : BoxShape.circle,
            borderRadius: borderRadius,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFF7A45), Color(0xFFFF2F7A)],
            ),
            boxShadow: [
              BoxShadow(color: const Color(0xFFFF3D6E).withValues(alpha: 0.65), blurRadius: 14, spreadRadius: 1),
            ],
          );
        }
        return BoxDecoration(
          shape: isLabelled ? BoxShape.rectangle : BoxShape.circle,
          borderRadius: borderRadius,
          color: const Color(0x8A171026),
          border: Border.all(color: const Color(0x52FF6F4A), width: 1.0),
        );

      case OsdButtonStyle.chroma:
        final squircleRadius = borderRadius ?? BorderRadius.circular(isPrimaryHero ? 15 : 11);
        if (isPrimaryHero) {
          return BoxDecoration(
            borderRadius: squircleRadius,
            color: skin.osdAccentColor,
            border: showFocus ? Border.all(color: Colors.white, width: 2.2) : null,
            boxShadow: [
              BoxShadow(
                color: skin.osdAccentColor.withValues(alpha: showFocus ? 0.62 : 0.34),
                blurRadius: showFocus ? 18 : 10,
              ),
            ],
          );
        }
        if (showFocus) {
          return BoxDecoration(
            borderRadius: squircleRadius,
            color: skin.osdAccentColor,
            boxShadow: [BoxShadow(color: skin.osdAccentColor.withValues(alpha: 0.52), blurRadius: 14)],
          );
        }
        return BoxDecoration(
          borderRadius: squircleRadius,
          color: const Color(0x2E8AD8E8),
          border: Border.all(color: const Color(0x408AD8E8), width: 1),
        );

      case OsdButtonStyle.solaris:
        final squircleRadius = borderRadius ?? BorderRadius.circular(isPrimaryHero ? 14 : 10);
        if (isPrimaryHero) {
          return BoxDecoration(
            borderRadius: squircleRadius,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF4DD0C5), Color(0xFFFFB74D)],
            ),
            border: showFocus ? Border.all(color: Colors.white, width: 2.2) : null,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFFB74D).withValues(alpha: showFocus ? 0.65 : 0.42),
                blurRadius: showFocus ? 20 : 14,
                spreadRadius: showFocus ? 1.5 : 0.5,
              ),
              BoxShadow(
                color: const Color(0xFF4DD0C5).withValues(alpha: showFocus ? 0.50 : 0.32),
                blurRadius: showFocus ? 14 : 10,
              ),
            ],
          );
        }
        if (showFocus) {
          return BoxDecoration(
            borderRadius: squircleRadius,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF4DD0C5), Color(0xFFFFB74D)],
            ),
            boxShadow: [
              BoxShadow(color: const Color(0xFFFFB74D).withValues(alpha: 0.55), blurRadius: 14, spreadRadius: 1),
            ],
          );
        }
        return BoxDecoration(
          borderRadius: squircleRadius,
          color: const Color(0x88132834),
          border: Border.all(color: const Color(0x66F0A442), width: 1.0),
        );
    }
  }

  Color _resolveSkinnedIconColor(AppSkinSpec skin, {required bool showFocus}) {
    switch (skin.osdButtonStyle) {
      case OsdButtonStyle.classic:
      case OsdButtonStyle.glass:
      case OsdButtonStyle.noir:
        return showFocus ? Colors.black.withValues(alpha: iconColor.a) : iconColor;
      case OsdButtonStyle.neon:
        if (isPrimaryHero || showFocus) return Colors.white.withValues(alpha: iconColor.a);
        return iconColor;
      case OsdButtonStyle.chroma:
      case OsdButtonStyle.solaris:
        if (isPrimaryHero || showFocus) return const Color(0xFF0A161D).withValues(alpha: iconColor.a);
        return isActive ? skin.osdAccentColor : iconColor;
    }
  }
}

/// Drop shadow that separates focused player chrome from a bright frame.
const BoxShadow playerFocusShadow = BoxShadow(color: Color(0x59000000), blurRadius: 14, offset: Offset(0, 4));

/// Radius of the knob a focused timeline shows in place of its handle.
const double playerFocusKnobRadius = 9;

/// Paints the focused-timeline knob: a white disc with the same shadow as
/// [PlayerFocusDisc], shared by the VOD slider thumb and the live-TV painter.
void paintPlayerFocusKnob(Canvas canvas, Offset center) {
  canvas.drawCircle(
    center + playerFocusShadow.offset / 2,
    playerFocusKnobRadius,
    Paint()
      ..color = playerFocusShadow.color
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, playerFocusShadow.blurSigma),
  );
  canvas.drawCircle(center, playerFocusKnobRadius, Paint()..color = Colors.white);
}
