import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../../services/device_performance.dart';
import '../../../services/settings_service.dart';
import '../../../theme/app_skin.dart';
import '../../app_icon.dart';

/// Gradient scrim that hosts the content strip once it is on screen.
///
/// [chevron] points back at the controls the strip replaced — down for the
/// mobile swipe, up for D-pad focus. [padding] compensates for the strip's
/// own horizontal padding, which differs between touch and focus navigation.
class ContentStripPanel extends StatelessWidget {
  final EdgeInsetsGeometry padding;
  final IconData chevron;
  final Widget child;

  const ContentStripPanel({super.key, required this.padding, required this.chevron, required this.child});

  @override
  Widget build(BuildContext context) {
    final skin = AppSkinSpec.of(SettingsService.instanceOrNull?.read(SettingsService.appSkin) ?? AppSkin.classic);
    if (skin.isClassic) {
      return Container(
        padding: padding,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.black.withValues(alpha: 0.65), Colors.black.withValues(alpha: 0.7)],
            stops: const [0.0, 0.42, 1.0],
          ),
        ),
        child: Column(
          mainAxisSize: .min,
          children: [
            AppIcon(chevron, color: Colors.white38, size: 20),
            const SizedBox(height: 4),
            child,
          ],
        ),
      );
    }

    final radius = BorderRadius.circular(skin.osdPanelRadius);
    final useBlur = skin.blurOsd && !DevicePerformance.isReduced;
    final body = Column(
      mainAxisSize: .min,
      children: [
        AppIcon(chevron, color: skin.osdAccentColor.withValues(alpha: 0.78), size: 20),
        const SizedBox(height: 6),
        child,
      ],
    );
    final panel = Container(
      padding: skin.floatingOsd ? const EdgeInsets.fromLTRB(12, 10, 12, 12) : padding,
      decoration: BoxDecoration(
        color: skin.osdSurfaceEndColor == null ? skin.osdSurfaceColor : null,
        gradient: skin.osdSurfaceEndColor != null
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [skin.osdSurfaceColor, skin.osdSurfaceEndColor!],
              )
            : null,
        borderRadius: skin.floatingOsd ? radius : null,
        border: skin.floatingOsd
            ? (skin.osdBorderColor != null ? Border.all(color: skin.osdBorderColor!, width: 1.15) : null)
            : (skin.osdBorderColor != null ? Border(top: BorderSide(color: skin.osdBorderColor!, width: 1)) : null),
        boxShadow: skin.floatingOsd
            ? [BoxShadow(color: Colors.black.withValues(alpha: 0.50), blurRadius: 28, offset: const Offset(0, 10))]
            : null,
      ),
      child: body,
    );

    if (!skin.floatingOsd) return panel;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
      child: ClipRRect(
        borderRadius: radius,
        child: useBlur
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: skin.osdBlurSigma, sigmaY: skin.osdBlurSigma),
                child: panel,
              )
            : panel,
      ),
    );
  }
}

/// Chevron pinned to the bottom of the controls hinting that the content
/// strip can be pulled into view. Must be placed directly in a [Stack].
class ContentStripHint extends StatelessWidget {
  final IconData chevron;

  const ContentStripHint(this.chevron, {super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned(left: 0, right: 0, bottom: 12, child: AppIcon(chevron, color: Colors.white24, size: 24));
  }
}
