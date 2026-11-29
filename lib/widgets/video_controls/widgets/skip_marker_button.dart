import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:material_symbols_icons/symbols.dart';

import '../../../focus/focus_theme.dart';
import '../../../focus/focusable_wrapper.dart';
import '../../../i18n/strings.g.dart';
import '../../../media/media_source_info.dart';
import '../../../services/device_performance.dart';
import '../../../services/settings_service.dart';
import '../../../theme/app_skin.dart';
import '../../../theme/mono_tokens.dart';
import '../../app_icon.dart';

class SkipMarkerButton extends StatelessWidget {
  final MediaMarker marker;
  final Duration playerDuration;
  final bool hasNextEpisode;
  final bool isAutoSkipActive;
  final bool shouldShowAutoSkip;
  final int autoSkipDelay;
  final double autoSkipProgress;
  final FocusNode focusNode;
  final VoidCallback onActivate;
  final VoidCallback onFocusDown;

  const SkipMarkerButton({
    super.key,
    required this.marker,
    required this.playerDuration,
    required this.hasNextEpisode,
    required this.isAutoSkipActive,
    required this.shouldShowAutoSkip,
    required this.autoSkipDelay,
    required this.autoSkipProgress,
    required this.focusNode,
    required this.onActivate,
    required this.onFocusDown,
  });

  @override
  Widget build(BuildContext context) {
    final isCredits = marker.isCredits;
    final creditsAtEnd =
        isCredits && playerDuration > Duration.zero && (playerDuration - marker.endTime).inMilliseconds <= 1000;
    final showNextEpisode = creditsAtEnd && hasNextEpisode;
    String baseButtonText;
    if (showNextEpisode) {
      baseButtonText = t.videoControls.nextEpisode;
    } else if (isCredits) {
      baseButtonText = t.videoControls.skipCredits;
    } else {
      baseButtonText = t.videoControls.skipIntro;
    }

    final remainingSeconds = isAutoSkipActive && shouldShowAutoSkip
        ? (autoSkipDelay - (autoSkipProgress * autoSkipDelay)).ceil().clamp(0, autoSkipDelay)
        : 0;

    final showAutoSkipCountdown = isAutoSkipActive && shouldShowAutoSkip;
    final buttonText = showAutoSkipCountdown && remainingSeconds > 0
        ? '$baseButtonText ($remainingSeconds)'
        : baseButtonText;
    final buttonIcon = showNextEpisode ? Symbols.skip_next_rounded : Symbols.fast_forward_rounded;
    final skin = AppSkinSpec.of(SettingsService.instanceOrNull?.read(SettingsService.appSkin) ?? AppSkin.classic);
    final double cornerRadius = switch (skin.osdButtonStyle) {
      OsdButtonStyle.classic => tokens(context).radiusSm,
      OsdButtonStyle.chroma || OsdButtonStyle.solaris => 12.0,
      OsdButtonStyle.noir => 8.0,
      OsdButtonStyle.glass || OsdButtonStyle.neon => 999.0,
    };
    final borderRadius = BorderRadius.circular(cornerRadius);
    final useBlur = !skin.isClassic && skin.blurOsd && !DevicePerformance.isReduced;
    final clampedProgress = autoSkipProgress.clamp(0.0, 1.0);

    final Widget pillContent = skin.isClassic
        ? Stack(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  borderRadius: borderRadius,
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 2)),
                  ],
                ),
                child: Row(
                  mainAxisSize: .min,
                  children: [
                    Text(
                      buttonText,
                      style: const TextStyle(color: Colors.black, fontSize: 16, fontWeight: .w600),
                    ),
                    const SizedBox(width: 8),
                    AppIcon(buttonIcon, fill: 1, color: Colors.black, size: 20),
                  ],
                ),
              ),
              if (isAutoSkipActive && shouldShowAutoSkip)
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: borderRadius,
                    child: Row(
                      children: [
                        Expanded(
                          flex: (clampedProgress * 100).round(),
                          child: Container(
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.2),
                              borderRadius: borderRadius,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: ((1.0 - clampedProgress) * 100).round(),
                          child: Container(decoration: const BoxDecoration(color: Colors.transparent)),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          )
        : Container(
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.48), blurRadius: 18, offset: const Offset(0, 6)),
                BoxShadow(color: skin.focusGlowPrimary.withValues(alpha: 0.20), blurRadius: 14),
              ],
            ),
            child: ClipRRect(
              borderRadius: borderRadius,
              child: BackdropFilter(
                enabled: useBlur,
                filter: ImageFilter.blur(sigmaX: skin.osdBlurSigma, sigmaY: skin.osdBlurSigma),
                child: Stack(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      decoration: BoxDecoration(
                        color: skin.osdSurfaceEndColor == null ? skin.osdSurfaceColor : null,
                        gradient: skin.osdSurfaceEndColor != null
                            ? LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [skin.osdSurfaceColor, skin.osdSurfaceEndColor!],
                              )
                            : null,
                        borderRadius: borderRadius,
                        border: Border.all(
                          color: skin.osdBorderColor ?? skin.osdAccentColor.withValues(alpha: 0.55),
                          width: 1.25,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: .min,
                        children: [
                          Text(
                            buttonText,
                            style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: .w600),
                          ),
                          const SizedBox(width: 8),
                          AppIcon(buttonIcon, fill: 1, color: skin.osdAccentColor, size: 20),
                        ],
                      ),
                    ),
                    if (isAutoSkipActive && shouldShowAutoSkip)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Stack(
                            children: [
                              FractionallySizedBox(
                                widthFactor: clampedProgress,
                                heightFactor: 1.0,
                                alignment: Alignment.centerLeft,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [for (final c in skin.timelineGradientColors) c.withValues(alpha: 0.28)],
                                    ),
                                  ),
                                ),
                              ),
                              Align(
                                alignment: Alignment.bottomLeft,
                                child: FractionallySizedBox(
                                  widthFactor: clampedProgress,
                                  child: Container(
                                    height: 3,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(colors: skin.timelineGradientColors),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );

    return FocusableWrapper(
      focusNode: focusNode,
      onSelect: _activate,
      borderRadius: cornerRadius.clamp(0.0, 28.0),
      useBackgroundFocus: true,
      focusColor: skin.isClassic ? FocusTheme.onMediaFocusFill : skin.osdAccentColor.withValues(alpha: 0.24),
      autoScroll: false,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.arrowDown) {
          onFocusDown();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Material(
        color: Colors.transparent,
        child: InkWell(onTap: _activate, borderRadius: borderRadius, child: pillContent),
      ),
    );
  }

  void _activate() => onActivate();
}
