import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../../focus/focusable_button.dart';
import '../../../focus/input_mode_tracker.dart';
import '../../../i18n/strings.g.dart';
import '../../../media/ids.dart';
import '../../../media/media_item.dart';
import '../../../media/media_item_types.dart';
import '../../../providers/playback_state_provider.dart';
import '../../../services/device_performance.dart';
import '../../../services/download_artwork_service.dart';
import '../../../services/download_storage_service.dart';
import '../../../services/pip_service.dart';
import '../../../services/settings_service.dart';
import '../../../theme/app_skin.dart';
import '../../../utils/platform_detector.dart';
import '../../../utils/provider_extensions.dart';
import '../../../watch_together/providers/watch_together_provider.dart';
import '../../../watch_together/widgets/watch_together_overlay.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/optimized_media_image.dart';
import '../../../widgets/settings_builder.dart';
import '../../../widgets/video_controls/player_chrome_controller.dart';

AppSkinSpec _activePromptSkin() =>
    AppSkinSpec.of(SettingsService.instanceOrNull?.read(SettingsService.appSkin) ?? AppSkin.classic);

double _promptButtonRadius(AppSkinSpec skin) => switch (skin.osdButtonStyle) {
  OsdButtonStyle.chroma || OsdButtonStyle.solaris => 12.0,
  OsdButtonStyle.noir => 8.0,
  OsdButtonStyle.glass || OsdButtonStyle.neon => 999.0,
  OsdButtonStyle.classic => 20.0,
};

({List<Color>? gradient, Color background, Color foreground, List<BoxShadow> shadow}) _promptPrimaryColors(
  AppSkinSpec skin,
) => switch (skin.osdButtonStyle) {
  OsdButtonStyle.classic => (gradient: null, background: Colors.white, foreground: Colors.black, shadow: const []),
  OsdButtonStyle.glass => (
    gradient: null,
    background: Colors.white.withValues(alpha: 0.94),
    foreground: const Color(0xFF0A0E14),
    shadow: [BoxShadow(color: Colors.white.withValues(alpha: 0.36), blurRadius: 14)],
  ),
  OsdButtonStyle.noir => (
    gradient: null,
    background: skin.osdAccentColor,
    foreground: Colors.black,
    shadow: [BoxShadow(color: skin.osdAccentColor.withValues(alpha: 0.42), blurRadius: 14)],
  ),
  OsdButtonStyle.neon => (
    gradient: const [Color(0xFFFF7A45), Color(0xFFFF2F7A)],
    background: Colors.transparent,
    foreground: Colors.white,
    shadow: [BoxShadow(color: const Color(0xFFFF3D6E).withValues(alpha: 0.50), blurRadius: 16)],
  ),
  OsdButtonStyle.chroma => (
    gradient: null,
    background: skin.osdAccentColor,
    foreground: const Color(0xFF0A161D),
    shadow: [BoxShadow(color: skin.osdAccentColor.withValues(alpha: 0.42), blurRadius: 14)],
  ),
  OsdButtonStyle.solaris => (
    gradient: const [Color(0xFF4DD0C5), Color(0xFFFFB74D)],
    background: Colors.transparent,
    foreground: const Color(0xFF0A161D),
    shadow: [
      BoxShadow(color: const Color(0xFFFFB74D).withValues(alpha: 0.42), blurRadius: 14),
      BoxShadow(color: const Color(0xFF4DD0C5).withValues(alpha: 0.30), blurRadius: 12),
    ],
  ),
};

Widget _buildSkinnedPrimaryPromptButton({
  required AppSkinSpec skin,
  required VoidCallback onPressed,
  required Widget child,
}) {
  final style = _promptPrimaryColors(skin);
  final radius = _promptButtonRadius(skin);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
  final button = FilledButton(
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: style.gradient != null ? Colors.transparent : style.background,
      shadowColor: Colors.transparent,
      foregroundColor: style.foreground,
      shape: shape,
      padding: const EdgeInsets.symmetric(vertical: 12),
      textStyle: const TextStyle(fontWeight: FontWeight.w700),
    ),
    child: child,
  );
  if (skin.isClassic) return button;
  return DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      color: style.gradient == null ? style.background : null,
      gradient: style.gradient != null
          ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: style.gradient!)
          : null,
      boxShadow: style.shadow,
    ),
    child: button,
  );
}

class VideoPlayerMacPipPlaceholder extends StatelessWidget {
  const VideoPlayerMacPipPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: PipService().isPipActive,
      builder: (context, isInPip, child) {
        if (!isInPip) return const SizedBox.shrink();
        return Positioned.fill(
          child: Container(
            color: Colors.black,
            child: Center(
              child: Column(
                mainAxisSize: .min,
                children: [
                  AppIcon(Symbols.picture_in_picture_alt_rounded, size: 48, color: Colors.white.withValues(alpha: 0.5)),
                  const SizedBox(height: 12),
                  Text(
                    t.videoControls.pipActive,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 14),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The player's loading spinner.
///
/// Labelled rather than silent: a bare [CircularProgressIndicator] contributes
/// no semantics at all, so a screen reader announced nothing while the picture
/// was still coming up. The label also makes "the first frame has not rendered
/// yet" an observable state instead of something inferred from the chrome,
/// which a television no longer raises on startup (#1765).
class PlayerLoadingIndicator extends StatelessWidget {
  final double strokeWidth;

  const PlayerLoadingIndicator({super.key, this.strokeWidth = 4});

  @override
  Widget build(BuildContext context) {
    final skin = _activePromptSkin();
    return CircularProgressIndicator(
      color: skin.isClassic ? Colors.white : skin.osdAccentColor,
      strokeWidth: strokeWidth,
      semanticsLabel: t.videoControls.loadingVideo,
    );
  }
}

class VideoPlayerBufferingOverlay extends StatelessWidget {
  final ValueListenable<bool> isBuffering;
  final ValueListenable<bool> hasFirstFrame;
  final ValueListenable<bool> isExiting;

  const VideoPlayerBufferingOverlay({
    super.key,
    required this.isBuffering,
    required this.hasFirstFrame,
    required this.isExiting,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: PipService().isPipActive,
      builder: (context, isInPip, child) {
        if (isInPip) return const SizedBox.shrink();
        return ValueListenableBuilder<bool>(
          valueListenable: isBuffering,
          builder: (context, buffering, child) {
            return ValueListenableBuilder<bool>(
              valueListenable: hasFirstFrame,
              builder: (context, hasFrame, child) {
                if ((!buffering && hasFrame) || isExiting.value) return const SizedBox.shrink();
                final skin = _activePromptSkin();
                final isSquircle =
                    skin.osdButtonStyle == OsdButtonStyle.chroma || skin.osdButtonStyle == OsdButtonStyle.solaris;
                final radius = BorderRadius.circular(isSquircle ? 20 : 999);
                return Positioned.fill(
                  child: IgnorePointer(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: skin.isClassic
                            ? BoxDecoration(color: Colors.black.withValues(alpha: 0.5), shape: BoxShape.circle)
                            : BoxDecoration(
                                color: skin.osdSurfaceColor,
                                borderRadius: radius,
                                border: skin.osdBorderColor != null
                                    ? Border.all(color: skin.osdBorderColor!, width: 1.2)
                                    : null,
                                boxShadow: [
                                  BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 18),
                                  BoxShadow(color: skin.focusGlowPrimary.withValues(alpha: 0.20), blurRadius: 14),
                                ],
                              ),
                        child: const PlayerLoadingIndicator(strokeWidth: 3),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

/// The room's surfaces over the player: the reconnecting pill, the mismatch
/// prompt (a sheet in the player's host), and the play-blocked prompt.
class VideoPlayerWatchTogetherOverlays extends StatelessWidget {
  const VideoPlayerWatchTogetherOverlays({super.key});

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Selector<WatchTogetherProvider, bool>(
            selector: (_, provider) => provider.isReconnecting,
            builder: (context, reconnecting, child) {
              if (!reconnecting) return const SizedBox.shrink();
              return Positioned(
                bottom: 120,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: const BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.all(Radius.circular(20)),
                    ),
                    child: Row(
                      mainAxisSize: .min,
                      children: [
                        if (PlatformDetector.isTV())
                          const AppIcon(Symbols.sync_rounded, size: 14, color: Colors.white)
                        else
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          ),
                        const SizedBox(width: 8),
                        Text(t.watchTogether.reconnecting, style: const TextStyle(color: Colors.white, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const WatchMismatchPromptLauncher(),
          const _WatchPlayBlockedPrompt(),
        ],
      ),
    );
  }
}

/// The player refused to start in a playing room: a Play button that starts
/// it, focused for the D-pad while it shows, and focus handed back after.
class _WatchPlayBlockedPrompt extends StatefulWidget {
  const _WatchPlayBlockedPrompt();

  @override
  State<_WatchPlayBlockedPrompt> createState() => _WatchPlayBlockedPromptState();
}

class _WatchPlayBlockedPromptState extends State<_WatchPlayBlockedPrompt> {
  final _playFocusNode = FocusNode(debugLabel: 'WatchPlayBlockedPlay');
  FocusNode? _returnFocus;
  bool _shown = false;

  @override
  void dispose() {
    _playFocusNode.dispose();
    super.dispose();
  }

  void _sync(bool visible) {
    if (visible == _shown) return;
    _shown = visible;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || visible != _shown) return;
      if (!visible) return _restoreFocus();
      if (!InputModeTracker.isKeyboardMode(context, listen: false)) return;
      final current = FocusManager.instance.primaryFocus;
      _returnFocus = identical(current, _playFocusNode) ? null : current;
      _playFocusNode.requestFocus();
    });
  }

  void _restoreFocus() {
    final target = _returnFocus;
    _returnFocus = null;
    if (!_playFocusNode.hasFocus) return;
    if (target != null && target.context != null && target.canRequestFocus) {
      target.requestFocus();
    } else {
      _playFocusNode.unfocus(disposition: UnfocusDisposition.previouslyFocusedChild);
    }
  }

  void _play() {
    _restoreFocus();
    unawaited(context.read<WatchTogetherProvider>().playBlockedPlayer());
  }

  @override
  Widget build(BuildContext context) {
    final visible = context.select<WatchTogetherProvider, bool>((provider) => provider.playBlocked);
    _sync(visible);
    if (!visible) return const SizedBox.shrink();
    return ValueListenableBuilder<bool>(
      valueListenable: PipService().isPipActive,
      builder: (context, inPip, child) => inPip ? const SizedBox.shrink() : child!,
      child: Positioned(
        right: 24,
        bottom: 100,
        child: _VideoPlayerPromptCard(
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .start,
            children: [
              Text(
                t.watchTogether.playBlockedTitle,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12, fontWeight: .w500),
              ),
              const SizedBox(height: 4),
              Text(
                t.watchTogether.playBlockedDescription,
                style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: .w600),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FocusableButton(
                  focusNode: _playFocusNode,
                  onPressed: _play,
                  autoScroll: false,
                  onNavigateUp: () {},
                  onNavigateDown: () {},
                  useBackgroundFocus: true,
                  child: _buildSkinnedPrimaryPromptButton(
                    skin: _activePromptSkin(),
                    onPressed: _play,
                    child: Row(
                      mainAxisAlignment: .center,
                      mainAxisSize: .min,
                      children: [
                        const AppIcon(Symbols.play_arrow_rounded, fill: 1, size: 18),
                        const SizedBox(width: 8),
                        Text(t.common.play),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class VideoPlayerExitOverlay extends StatelessWidget {
  final ValueListenable<bool> isExiting;

  const VideoPlayerExitOverlay({super.key, required this.isExiting});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: isExiting,
      builder: (context, exiting, child) {
        if (!exiting) return const SizedBox.shrink();
        return const Positioned.fill(child: ColoredBox(color: Colors.black));
      },
    );
  }
}

class VideoPlayerPlayNextOverlay extends StatelessWidget {
  final bool visible;
  final MediaItem? nextEpisode;
  final ValueListenable<int> autoPlayCountdown;
  final FocusNode cancelFocusNode;
  final FocusNode confirmFocusNode;
  final PlayerChromeController chromeController;
  final VoidCallback onCancel;
  final VoidCallback onPlayNext;

  const VideoPlayerPlayNextOverlay({
    super.key,
    required this.visible,
    required this.nextEpisode,
    required this.autoPlayCountdown,
    required this.cancelFocusNode,
    required this.confirmFocusNode,
    required this.chromeController,
    required this.onCancel,
    required this.onPlayNext,
  });

  @override
  Widget build(BuildContext context) {
    final episode = nextEpisode;
    if (episode == null) return const SizedBox.shrink();
    // Resolved only while shown: the overlay sits in the player build with
    // visible=false for the whole episode, and the lookup hashes the artwork
    // path per call.
    final backdrop = visible ? _buildThumbnailBackdrop(context, episode) : null;
    return _VideoPlayerPromptShell(
      visible: visible,
      chromeController: chromeController,
      focusNodes: [cancelFocusNode, confirmFocusNode],
      backdrop: backdrop,
      children: [
        // Clear region that keeps the still visible above the scrimmed text.
        if (backdrop != null) const SizedBox(height: 110),
        _PlayNextEpisodeHeader(episode: episode),
        const SizedBox(height: 12),
        _VideoPlayerPromptActions(
          cancelLabel: t.common.cancel,
          cancelFocusNode: cancelFocusNode,
          onCancel: onCancel,
          confirmFocusNode: confirmFocusNode,
          onConfirm: onPlayNext,
          confirmChildren: [
            ValueListenableBuilder<int>(
              valueListenable: autoPlayCountdown,
              builder: (context, countdown, child) {
                if (countdown <= 0) return Text(t.videoControls.playNext);
                return Row(
                  mainAxisSize: .min,
                  children: [
                    Text('$countdown'),
                    const SizedBox(width: 4),
                    const AppIcon(Symbols.play_arrow_rounded, fill: 1, size: 18),
                  ],
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  /// The next episode's 16:9 video-frame still, painted edge-to-edge behind
  /// the prompt text under the card's scrim (#2166).
  ///
  /// Null keeps the original text-only card: the item has no thumb, or
  /// nothing could serve one (no live client and no artwork directory for a
  /// downloaded copy). A load that starts and fails degrades to the dark card
  /// via the shrinking placeholder/error widgets instead of a fallback icon.
  Widget? _buildThumbnailBackdrop(BuildContext context, MediaItem episode) {
    final thumbPath = episode.thumbPath;
    if (thumbPath == null) return null;
    final serverId = serverIdOrNull(episode.serverId);
    final client = context.tryGetMediaClientForServer(serverId);
    final localFilePath = serverId == null
        ? null
        : DownloadArtworkService.localPathSync(DownloadStorageService.instance, serverId, thumbPath);
    if (client == null && localFilePath == null) return null;
    final image = OptimizedMediaImage.thumb(
      client: client,
      imagePath: thumbPath,
      localFilePath: localFilePath,
      fit: BoxFit.cover,
      placeholder: (_, _) => const SizedBox.shrink(),
      errorWidget: (_, _, _) => const SizedBox.shrink(),
    );
    // The next episode is unwatched by definition, so hide-spoilers users get
    // the same blurred still as the queue strip and episode cards.
    return SettingValueBuilder<bool>(
      pref: SettingsService.hideSpoilers,
      builder: (context, hideSpoilers, _) {
        if (!hideSpoilers || !episode.shouldHideSpoiler) return image;
        return ClipRect(
          child: ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 12, sigmaY: 12), child: image),
        );
      },
    );
  }
}

class _PlayNextEpisodeHeader extends StatelessWidget {
  final MediaItem episode;

  const _PlayNextEpisodeHeader({required this.episode});

  @override
  Widget build(BuildContext context) {
    final skin = _activePromptSkin();
    final overlineColor = skin.isClassic ? Colors.white.withValues(alpha: 0.7) : skin.osdAccentColor;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: .start,
            children: [
              Consumer<PlaybackStateProvider>(
                builder: (context, playbackState, child) {
                  final isShuffleActive = playbackState.isShuffleActive;
                  return Row(
                    children: [
                      Text(
                        t.videoControls.nextEpisode,
                        style: TextStyle(
                          color: overlineColor,
                          fontSize: 12,
                          fontWeight: skin.isClassic ? FontWeight.w500 : FontWeight.w700,
                          letterSpacing: skin.isClassic ? 0.0 : 0.3,
                        ),
                      ),
                      if (isShuffleActive) ...[
                        const SizedBox(width: 4),
                        AppIcon(Symbols.shuffle_rounded, fill: 1, size: 12, color: overlineColor),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 4),
              if (episode.parentIndex != null && episode.index != null)
                Text(
                  'S${episode.parentIndex} E${episode.index} · ${episode.title}',
                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: .w600),
                  maxLines: 2,
                  overflow: .ellipsis,
                )
              else
                Text(
                  episode.title!,
                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: .w600),
                  maxLines: 2,
                  overflow: .ellipsis,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class VideoPlayerStillWatchingOverlay extends StatelessWidget {
  final bool visible;
  final ValueListenable<int> countdown;
  final FocusNode pauseFocusNode;
  final FocusNode continueFocusNode;
  final PlayerChromeController chromeController;
  final VoidCallback onPause;
  final VoidCallback onContinue;

  const VideoPlayerStillWatchingOverlay({
    super.key,
    required this.visible,
    required this.countdown,
    required this.pauseFocusNode,
    required this.continueFocusNode,
    required this.chromeController,
    required this.onPause,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    return _VideoPlayerPromptShell(
      visible: visible,
      chromeController: chromeController,
      focusNodes: [pauseFocusNode, continueFocusNode],
      children: [
        Text(
          t.videoControls.stillWatching,
          style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12, fontWeight: .w500),
        ),
        const SizedBox(height: 4),
        ValueListenableBuilder<int>(
          valueListenable: countdown,
          builder: (context, seconds, child) => Text(
            t.videoControls.pausingIn(seconds: '$seconds'),
            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: .w600),
          ),
        ),
        const SizedBox(height: 12),
        _VideoPlayerPromptActions(
          cancelLabel: t.videoControls.pauseButton,
          cancelFocusNode: pauseFocusNode,
          onCancel: onPause,
          confirmFocusNode: continueFocusNode,
          onConfirm: onContinue,
          confirmChildren: [
            ValueListenableBuilder<int>(
              valueListenable: countdown,
              builder: (context, seconds, child) => Text('$seconds'),
            ),
            const SizedBox(width: 4),
            Text(t.videoControls.continueWatching),
          ],
        ),
      ],
    );
  }
}

class _VideoPlayerPromptShell extends StatelessWidget {
  final bool visible;
  final PlayerChromeController chromeController;
  final List<FocusNode> focusNodes;

  /// Full-bleed artwork painted behind [children] under a darkening scrim.
  final Widget? backdrop;
  final List<Widget> children;

  const _VideoPlayerPromptShell({
    required this.visible,
    required this.chromeController,
    required this.focusNodes,
    this.backdrop,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: PipService().isPipActive,
      builder: (context, isInPip, child) {
        if (isInPip || !visible) {
          return const SizedBox.shrink();
        }
        return _VideoPlayerPromptPosition(
          chromeController: chromeController,
          child: _VideoPlayerPromptInteractionHold(
            chromeController: chromeController,
            focusNodes: focusNodes,
            child: _VideoPlayerPromptCard(
              backdrop: backdrop,
              child: Column(mainAxisSize: .min, crossAxisAlignment: .start, children: children),
            ),
          ),
        );
      },
    );
  }
}

class _VideoPlayerPromptActions extends StatelessWidget {
  final String cancelLabel;
  final FocusNode cancelFocusNode;
  final VoidCallback onCancel;
  final FocusNode confirmFocusNode;
  final VoidCallback onConfirm;
  final List<Widget> confirmChildren;

  const _VideoPlayerPromptActions({
    required this.cancelLabel,
    required this.cancelFocusNode,
    required this.onCancel,
    required this.confirmFocusNode,
    required this.onConfirm,
    required this.confirmChildren,
  });

  @override
  Widget build(BuildContext context) {
    final skin = _activePromptSkin();
    final buttonRadius = _promptButtonRadius(skin);
    return Row(
      children: [
        Expanded(
          child: FocusableButton(
            focusNode: cancelFocusNode,
            onPressed: onCancel,
            autoScroll: false,
            onNavigateRight: () => confirmFocusNode.requestFocus(),
            onNavigateUp: () {},
            onNavigateDown: () {},
            child: OutlinedButton(
              onPressed: onCancel,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: skin.isClassic ? null : Colors.white.withValues(alpha: 0.07),
                side: BorderSide(
                  color: skin.isClassic
                      ? Colors.white.withValues(alpha: 0.5)
                      : (skin.osdBorderColor ?? Colors.white.withValues(alpha: 0.35)),
                  width: skin.isClassic ? 1.0 : 1.1,
                ),
                shape: skin.isClassic
                    ? null
                    : RoundedRectangleBorder(borderRadius: BorderRadius.circular(buttonRadius)),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              child: Text(cancelLabel),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FocusableButton(
            focusNode: confirmFocusNode,
            onPressed: onConfirm,
            autoScroll: false,
            onNavigateLeft: () => cancelFocusNode.requestFocus(),
            onNavigateUp: () {},
            onNavigateDown: () {},
            useBackgroundFocus: true,
            child: _buildSkinnedPrimaryPromptButton(
              skin: skin,
              onPressed: onConfirm,
              child: Row(mainAxisAlignment: .center, children: confirmChildren),
            ),
          ),
        ),
      ],
    );
  }
}

class _VideoPlayerPromptPosition extends StatelessWidget {
  final PlayerChromeController chromeController;
  final Widget child;

  const _VideoPlayerPromptPosition({required this.chromeController, required this.child});

  @override
  Widget build(BuildContext context) {
    final skin = _activePromptSkin();
    return ValueListenableBuilder<bool>(
      valueListenable: chromeController,
      builder: (context, controlsShown, child) {
        return AnimatedPositioned(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          right: 24,
          bottom: controlsShown ? (skin.isClassic ? 100 : 156) : 24,
          child: child!,
        );
      },
      child: child,
    );
  }
}

class _VideoPlayerPromptCard extends StatelessWidget {
  /// See [_VideoPlayerPromptShell.backdrop].
  final Widget? backdrop;
  final Widget child;

  const _VideoPlayerPromptCard({this.backdrop, required this.child});

  @override
  Widget build(BuildContext context) {
    final skin = _activePromptSkin();
    final backdrop = this.backdrop;
    final content = Padding(padding: const EdgeInsets.all(16), child: child);
    final radius = BorderRadius.circular(skin.isClassic ? 12 : skin.panelRadius);
    final surfaceBase = skin.isClassic
        ? Colors.black.withValues(alpha: 0.9)
        : Color.alphaBlend(skin.osdSurfaceColor, Colors.black);
    final surfaceEnd = skin.isClassic
        ? null
        : (skin.osdSurfaceEndColor != null ? Color.alphaBlend(skin.osdSurfaceEndColor!, Colors.black) : null);

    if (skin.isClassic) {
      final decoration = BoxDecoration(color: surfaceBase, borderRadius: radius);
      if (backdrop == null) {
        return Container(width: 320, decoration: decoration, child: content);
      }
      return Container(
        width: 320,
        clipBehavior: Clip.antiAlias,
        decoration: decoration,
        child: Stack(
          children: [
            Positioned.fill(child: backdrop),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.35, 0.78],
                    colors: [
                      Colors.black.withValues(alpha: 0.05),
                      Colors.black.withValues(alpha: 0.25),
                      Colors.black.withValues(alpha: 0.92),
                    ],
                  ),
                ),
              ),
            ),
            content,
          ],
        ),
      );
    }

    final useBlur = skin.blurOsd && !DevicePerformance.isReduced && backdrop == null;
    final inner = Container(
      width: 320,
      decoration: BoxDecoration(
        color: surfaceEnd == null ? skin.osdSurfaceColor : null,
        gradient: surfaceEnd != null
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [skin.osdSurfaceColor, skin.osdSurfaceEndColor!],
              )
            : null,
        borderRadius: radius,
        border: skin.osdBorderColor != null ? Border.all(color: skin.osdBorderColor!, width: 1.2) : null,
      ),
      child: backdrop == null
          ? content
          : Stack(
              children: [
                Positioned.fill(child: backdrop),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.34, 0.76],
                        colors: [
                          surfaceBase.withValues(alpha: 0.08),
                          surfaceBase.withValues(alpha: 0.38),
                          (surfaceEnd ?? surfaceBase).withValues(alpha: 0.96),
                        ],
                      ),
                    ),
                  ),
                ),
                content,
                if (skin.osdBorderColor != null)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: radius,
                          border: Border.all(color: skin.osdBorderColor!, width: 1.2),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );

    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.54), blurRadius: 24, offset: const Offset(0, 10)),
          BoxShadow(color: skin.focusGlowPrimary.withValues(alpha: 0.16), blurRadius: 18),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: useBlur
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: skin.osdBlurSigma, sigmaY: skin.osdBlurSigma),
                child: inner,
              )
            : inner,
      ),
    );
  }
}

class _VideoPlayerPromptInteractionHold extends StatefulWidget {
  final PlayerChromeController chromeController;
  final List<FocusNode> focusNodes;
  final Widget child;

  const _VideoPlayerPromptInteractionHold({
    required this.chromeController,
    required this.focusNodes,
    required this.child,
  });

  @override
  State<_VideoPlayerPromptInteractionHold> createState() => _VideoPlayerPromptInteractionHoldState();
}

class _VideoPlayerPromptInteractionHoldState extends State<_VideoPlayerPromptInteractionHold> {
  bool _hovered = false;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _addFocusListeners(widget.focusNodes);
    _syncFocusState();
  }

  @override
  void didUpdateWidget(_VideoPlayerPromptInteractionHold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.focusNodes, widget.focusNodes)) {
      _removeFocusListeners(oldWidget.focusNodes);
      _addFocusListeners(widget.focusNodes);
      _syncFocusState();
    }
    if (oldWidget.chromeController != widget.chromeController) {
      oldWidget.chromeController.release(PlayerChromeHold.promptInteraction);
      _syncHold();
    }
  }

  @override
  void dispose() {
    _removeFocusListeners(widget.focusNodes);
    widget.chromeController.release(PlayerChromeHold.promptInteraction, notify: false, restartAutoHide: false);
    super.dispose();
  }

  void _addFocusListeners(List<FocusNode> nodes) {
    for (final node in nodes) {
      node.addListener(_syncFocusState);
    }
  }

  void _removeFocusListeners(List<FocusNode> nodes) {
    for (final node in nodes) {
      node.removeListener(_syncFocusState);
    }
  }

  void _syncFocusState() {
    final focused = widget.focusNodes.any((node) => node.hasFocus);
    if (_focused == focused) return;
    _focused = focused;
    _syncHold();
  }

  void _setHovered(bool hovered) {
    if (_hovered == hovered) return;
    _hovered = hovered;
    if (hovered) widget.chromeController.recordPointerActivity();
    _syncHold();
  }

  void _syncHold() {
    if (_hovered || _focused) {
      widget.chromeController.hold(PlayerChromeHold.promptInteraction);
    } else {
      widget.chromeController.release(PlayerChromeHold.promptInteraction);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => _setHovered(true),
      onHover: (_) => widget.chromeController.recordPointerActivity(),
      onExit: (_) => _setHovered(false),
      child: widget.child,
    );
  }
}
