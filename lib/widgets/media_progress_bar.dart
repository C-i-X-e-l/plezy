import 'package:flutter/material.dart';

import '../services/settings_service.dart';
import '../theme/app_skin.dart';

/// Reusable media progress bar widget for displaying watch progress
///
/// Shows a linear progress indicator based on viewOffset and duration.
/// Uses theme defaults when colors are not provided, and renders the active
/// skin's gradient progress bar on modern skins.
class MediaProgressBar extends StatelessWidget {
  final int viewOffset; // Progress position in milliseconds
  final int duration; // Total duration in milliseconds
  final Color? backgroundColor;
  final Color? valueColor;
  final double? minHeight;

  const MediaProgressBar({
    super.key,
    required this.viewOffset,
    required this.duration,
    this.backgroundColor,
    this.valueColor,
    this.minHeight,
  });

  @override
  Widget build(BuildContext context) {
    final progress = duration > 0 ? (viewOffset / duration).clamp(0.0, 1.0) : 0.0;
    final skin = AppSkinSpec.of(SettingsService.instanceOrNull?.read(SettingsService.appSkin) ?? AppSkin.classic);
    final height = minHeight ?? 4.0;

    if (skin.isClassic || valueColor != null) {
      return LinearProgressIndicator(
        value: progress,
        backgroundColor: backgroundColor ?? Theme.of(context).colorScheme.surfaceContainerHighest,
        valueColor: AlwaysStoppedAnimation<Color>(valueColor ?? Theme.of(context).colorScheme.primary),
        minHeight: height,
      );
    }

    final radius = BorderRadius.circular(height / 2);
    return ClipRRect(
      borderRadius: radius,
      child: Container(
        height: height,
        color: backgroundColor ?? Colors.white.withValues(alpha: 0.22),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: progress,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: skin.timelineGradientColors),
              borderRadius: radius,
            ),
          ),
        ),
      ),
    );
  }
}
