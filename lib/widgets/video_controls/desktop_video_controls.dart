import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';

import '../../focus/dpad_navigator.dart';
import '../../media/media_item.dart';
import '../../media/stepped_seek.dart';
import '../../mpv/mpv.dart';
import '../../media/media_source_info.dart';
import '../../services/device_performance.dart';
import '../../services/fullscreen_state_manager.dart';
import '../../services/live_seek_accumulator.dart';
import '../../services/scrub_preview_source.dart';
import '../../services/settings_service.dart';
import '../../services/video_volume_controller.dart';
import '../../theme/app_skin.dart';
import '../../utils/desktop_window_padding.dart';
import '../../utils/media_quality_labels.dart';
import '../../utils/platform_detector.dart';
import '../../utils/formatters.dart';
import '../../i18n/strings.g.dart';
import '../../models/livetv_capture_buffer.dart';
import '../app_bar_back_button.dart';
import '../app_icon.dart';
import '../system_clock.dart';
import 'models/track_controls_state.dart';
import 'player_chrome_controller.dart';
import 'widgets/content_strip.dart';
import 'widgets/content_strip_panel.dart';
import 'widgets/live_timeline_bar.dart';
import 'widgets/first_frame_guard.dart';
import 'widgets/finish_time_builder.dart';
import 'widgets/overlay_cover_art.dart';
import 'widgets/play_pause_stream_builder.dart';
import 'widgets/video_controls_header.dart';
import 'widgets/video_timeline_bar.dart';
import 'widgets/volume_control.dart';
import 'widgets/track_chapter_controls.dart';
import 'video_control_button.dart';

/// Desktop-specific video controls layout with top bar and bottom controls
class DesktopVideoControls extends StatefulWidget {
  final Player player;
  final VideoVolumeController volumeController;
  final MediaItem metadata;
  final VoidCallback? onNext;
  final VoidCallback? onPrevious;
  final VoidCallback onPlayPause;
  final List<MediaChapter> chapters;
  final bool chaptersLoaded;
  final bool showChapterMarkersOnTimeline;
  final int seekTimeSmall;
  final VoidCallback onSeekToPreviousChapter;
  final VoidCallback onSeekToNextChapter;
  final VoidCallback? onSeekBackward;
  final VoidCallback? onSeekForward;
  final ValueChanged<Duration> onSeek;
  final ValueChanged<Duration> onSeekEnd;
  final VoidCallback? onScrubStart;
  final VoidCallback? onScrubEnd;
  final IconData Function(int) getReplayIcon;
  final IconData Function(int) getForwardIcon;

  /// Called when focus activity occurs (to reset hide timer)
  final VoidCallback? onFocusActivity;

  /// Called to request focus on play/pause button (e.g., when controls shown via keyboard)
  final VoidCallback? onRequestPlayPauseFocus;

  /// Called when user navigates up from timeline (to hide controls)
  final VoidCallback? onHideControls;

  final TrackControlsState trackControlsState;
  final VoidCallback? onBack;

  /// Notifier for whether first video frame has rendered (shows loading state when false).
  final ValueNotifier<bool>? hasFirstFrame;

  /// Optional callback that returns thumbnail image bytes for a given timestamp.
  final ScrubFrame? Function(Duration time)? thumbnailDataBuilder;

  final String? liveChannelName;

  // Live TV time-shift
  final CaptureBuffer? captureBuffer;
  final bool isAtLiveEdge;
  final int Function(Duration position)? liveEpochForPosition;
  final ValueChanged<int>? onLiveSeek;

  /// Relative live-TV skip entry point (delta seconds); the parent accumulates
  /// and debounces, and reports back the seconds it actually applied.
  final LiveSeekBy? onLiveSeekBy;
  final VoidCallback? onJumpToLive;

  /// Whether to use dpad navigation for content strip (TV or keyboard nav mode)
  final bool useDpadNavigation;

  final String? serverId;

  final bool showQueueTab;

  /// Called when a queue item is selected in the content strip
  final Function(MediaItem)? onQueueItemSelected;

  /// Called to cancel auto-hide timer (e.g., when content strip is shown)
  final VoidCallback? onCancelAutoHide;

  final VoidCallback? onStartAutoHide;

  /// Called when content strip visibility changes
  final ValueChanged<bool>? onContentStripVisibilityChanged;
  final PlayerChromeController? chromeController;

  /// Called when a seek should be executed by the owning screen.
  final Future<void> Function(Duration position)? onSeekRequested;

  /// Called when a seek operation completes successfully.
  final Function(Duration position)? onSeekCompleted;

  const DesktopVideoControls({
    super.key,
    required this.player,
    required this.volumeController,
    required this.metadata,
    this.onNext,
    this.onPrevious,
    required this.onPlayPause,
    required this.chapters,
    required this.chaptersLoaded,
    this.showChapterMarkersOnTimeline = true,
    required this.seekTimeSmall,
    required this.onSeekToPreviousChapter,
    required this.onSeekToNextChapter,
    this.onSeekBackward,
    this.onSeekForward,
    required this.onSeek,
    required this.onSeekEnd,
    this.onScrubStart,
    this.onScrubEnd,
    required this.getReplayIcon,
    required this.getForwardIcon,
    this.onFocusActivity,
    this.onRequestPlayPauseFocus,
    this.onHideControls,
    this.trackControlsState = const TrackControlsState(),
    this.onBack,
    this.hasFirstFrame,
    this.thumbnailDataBuilder,
    this.liveChannelName,
    this.captureBuffer,
    this.isAtLiveEdge = true,
    this.liveEpochForPosition,
    this.onLiveSeek,
    this.onLiveSeekBy,
    this.onJumpToLive,
    required this.useDpadNavigation,
    this.serverId,
    this.showQueueTab = false,
    this.onQueueItemSelected,
    this.onCancelAutoHide,
    this.onStartAutoHide,
    this.onContentStripVisibilityChanged,
    this.chromeController,
    this.onSeekRequested,
    this.onSeekCompleted,
  });

  @override
  State<DesktopVideoControls> createState() => DesktopVideoControlsState();
}

class DesktopVideoControlsState extends State<DesktopVideoControls> {
  TrackControlsState get _trackControlsState => widget.trackControlsState;
  bool get _canControl => _trackControlsState.canControl;
  bool get _isLive => _trackControlsState.isLive;

  late final FocusNode _prevItemFocusNode;
  late final FocusNode _prevChapterFocusNode;
  late final FocusNode _skipBackFocusNode;
  late final FocusNode _playPauseFocusNode;
  late final FocusNode _skipForwardFocusNode;
  late final FocusNode _nextChapterFocusNode;
  late final FocusNode _nextItemFocusNode;
  late final FocusNode _goToLiveFocusNode;
  late final FocusNode _timelineFocusNode;

  late final FocusNode _volumeFocusNode;

  late final List<FocusNode> _trackControlFocusNodes;

  late final List<FocusNode> _buttonFocusNodes;
  late Stream<String?> _previousChapterLabelStream;
  late Stream<String?> _nextChapterLabelStream;

  LogicalKeyboardKey? _seekDirection; // Current direction being held
  int _seekRepeatCount = 0; // Consecutive key repeats for acceleration

  bool _showKeyRepeatThumbnail = false;
  Timer? _keyRepeatThumbnailTimer;
  late final DebouncedSeekAccumulator _timelineSeek;
  static const _keyRepeatThumbnailTimeout = Duration(milliseconds: 400);

  bool _contentStripVisible = false;
  final GlobalKey<ContentStripState> _contentStripKey = GlobalKey<ContentStripState>();

  FocusNode? _lastFocusedButtonNode;

  bool get _hasStripContent {
    return widget.chapters.isNotEmpty || (widget.showQueueTab && widget.onQueueItemSelected != null);
  }

  @override
  void initState() {
    super.initState();
    _prevItemFocusNode = FocusNode(debugLabel: 'PrevItem');
    _prevChapterFocusNode = FocusNode(debugLabel: 'PrevChapter');
    _skipBackFocusNode = FocusNode(debugLabel: 'SkipBack');
    _playPauseFocusNode = FocusNode(debugLabel: 'PlayPause');
    _skipForwardFocusNode = FocusNode(debugLabel: 'SkipForward');
    _nextChapterFocusNode = FocusNode(debugLabel: 'NextChapter');
    _nextItemFocusNode = FocusNode(debugLabel: 'NextItem');
    _goToLiveFocusNode = FocusNode(debugLabel: 'GoToLive');
    _timelineFocusNode = FocusNode(debugLabel: 'Timeline');
    _volumeFocusNode = FocusNode(debugLabel: 'Volume');

    // Create focus nodes for track controls (up to 8 buttons)
    _trackControlFocusNodes = List.generate(8, (i) => FocusNode(debugLabel: 'TrackControl$i'));

    _buttonFocusNodes = [
      _prevItemFocusNode,
      _prevChapterFocusNode,
      _skipBackFocusNode,
      _playPauseFocusNode,
      _skipForwardFocusNode,
      _nextChapterFocusNode,
      _nextItemFocusNode,
      _goToLiveFocusNode,
    ];
    _bindChapterLabelStreams();
    widget.chromeController?.addListener(_onChromeControllerChanged);
    _timelineSeek = DebouncedSeekAccumulator(
      currentPosition: () => widget.player.state.position,
      duration: () => widget.player.state.duration,
      seek: widget.onSeekEnd,
      playheadJumps: widget.player.streams.playheadJump,
      onChanged: () {
        if (mounted) setState(() {});
      },
    );
  }

  /// Drop a coalesced timeline burst that will never be committed, because what
  /// it was seeking through is being replaced.
  void abandonPendingSeek() => _timelineSeek.cancel();

  void _bindChapterLabelStreams() {
    if (widget.chapters.isEmpty) {
      _previousChapterLabelStream = const Stream<String?>.empty();
      _nextChapterLabelStream = const Stream<String?>.empty();
      return;
    }

    _previousChapterLabelStream = widget.player.streams.position.map(_getPreviousChapterLabel).distinct();
    _nextChapterLabelStream = widget.player.streams.position.map(_getNextChapterLabel).distinct();
  }

  @override
  void didUpdateWidget(DesktopVideoControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.player, widget.player) || !identical(oldWidget.chapters, widget.chapters)) {
      _bindChapterLabelStreams();
    }
    if (oldWidget.player != widget.player) {
      _timelineSeek.attachPlayheadJumps(widget.player.streams.playheadJump);
    }
    if (oldWidget.chromeController != widget.chromeController) {
      oldWidget.chromeController?.removeListener(_onChromeControllerChanged);
      widget.chromeController?.addListener(_onChromeControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.chromeController?.removeListener(_onChromeControllerChanged);
    _keyRepeatThumbnailTimer?.cancel();
    _timelineSeek.dispose();
    _prevItemFocusNode.dispose();
    _prevChapterFocusNode.dispose();
    _skipBackFocusNode.dispose();
    _playPauseFocusNode.dispose();
    _skipForwardFocusNode.dispose();
    _nextChapterFocusNode.dispose();
    _nextItemFocusNode.dispose();
    _goToLiveFocusNode.dispose();
    _timelineFocusNode.dispose();
    _volumeFocusNode.dispose();
    for (final node in _trackControlFocusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _onChromeControllerChanged() {
    if (widget.chromeController?.contentStripVisible == false) {
      hideContentStrip();
    }
  }

  /// Move focus to the play/pause button.
  ///
  /// Raw mechanism: it does not decide whether focus *should* enter the chrome.
  /// A key that raises the chrome makes that decision with
  /// `eventRequestsFocusNavigation` before queueing a play/pause focus request
  /// on the chrome; internal hand-offs (the skip-marker button's
  /// ArrowDown, an item swap) are already inside a focus session.
  void requestPlayPauseFocus() {
    _playPauseFocusNode.requestFocus();
  }

  /// Hide content strip (called by parent when controls hide)
  void hideContentStrip() {
    if (_contentStripVisible) {
      setState(() {
        _contentStripVisible = false;
      });
      widget.onContentStripVisibilityChanged?.call(false);
    }
  }

  /// Dismiss content strip and restore focus (called by parent on BACK key)
  void dismissContentStrip() {
    if (!_contentStripVisible) return;
    _onContentStripNavigateUp();
  }

  /// Handle left navigation from first track control - go to volume (or last button on TV)
  void navigateFromTrackToVolume() {
    if (PlatformDetector.isTV()) {
      // On TV (no volume), go to last mounted button
      for (int i = _buttonFocusNodes.length - 1; i >= 0; i--) {
        if (_buttonFocusNodes[i].context != null) {
          _buttonFocusNodes[i].requestFocus();
          widget.onFocusActivity?.call();
          return;
        }
      }
      _playPauseFocusNode.requestFocus(); // fallback
    } else {
      _volumeFocusNode.requestFocus();
    }
    widget.onFocusActivity?.call();
  }

  void _onFocusChange(bool hasFocus) {
    if (hasFocus) {
      widget.onFocusActivity?.call();
    } else {
      // Reset progressive seek state when timeline loses focus
      _timelineSeek.flush();
      _resetSeekState();
    }
  }

  /// Track the last focused button node for returning from content strip
  void _onButtonRowFocusChange(bool hasFocus) {
    if (hasFocus) {
      widget.onFocusActivity?.call();
      // Find which button or track control has focus
      for (final node in _buttonFocusNodes) {
        if (node.hasFocus) {
          _lastFocusedButtonNode = node;
          return;
        }
      }
      for (final node in _trackControlFocusNodes) {
        if (node.hasFocus) {
          _lastFocusedButtonNode = node;
          return;
        }
      }
      if (_volumeFocusNode.hasFocus) {
        _lastFocusedButtonNode = _volumeFocusNode;
      }
    }
  }

  void _showContentStrip() {
    if (!widget.useDpadNavigation || !_hasStripContent) return;
    if (_contentStripVisible) {
      // Already visible - focus into it
      _contentStripKey.currentState?.requestInitialFocus();
      return;
    }

    setState(() {
      _contentStripVisible = true;
    });
    widget.onContentStripVisibilityChanged?.call(true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _contentStripKey.currentState?.requestInitialFocus();
    });
  }

  void _onContentStripNavigateUp() {
    // Hide content strip and show normal controls again
    setState(() {
      _contentStripVisible = false;
    });
    widget.onContentStripVisibilityChanged?.call(false);

    // Return focus to the last focused button (or play/pause as fallback)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = _lastFocusedButtonNode;
      if (target != null && target.context != null) {
        target.requestFocus();
      } else {
        _playPauseFocusNode.requestFocus();
      }
      widget.onFocusActivity?.call();
    });
  }

  /// Handle directional navigation for bottom control row.
  ///
  /// Returns [KeyEventResult.handled] if the key was processed,
  /// [KeyEventResult.ignored] otherwise.
  /// UP always navigates to timeline.
  KeyEventResult _handleDirectionalNavigation(KeyEvent event, {FocusNode? leftTarget, FocusNode? rightTarget}) {
    if (!event.isActionable) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.arrowLeft) {
      leftTarget?.requestFocus();
      widget.onFocusActivity?.call();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowRight) {
      rightTarget?.requestFocus();
      widget.onFocusActivity?.call();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowUp) {
      _timelineFocusNode.requestFocus();
      widget.onFocusActivity?.call();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowDown) {
      if (widget.useDpadNavigation && _hasStripContent) {
        _showContentStrip();
        return KeyEventResult.handled;
      }
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  /// Handle key events for horizontal button navigation
  KeyEventResult _handleButtonKeyEvent(FocusNode _, KeyEvent event, int index) {
    // Find nearest mounted left neighbor
    FocusNode? leftTarget;
    for (int i = index - 1; i >= 0; i--) {
      if (_buttonFocusNodes[i].context != null) {
        leftTarget = _buttonFocusNodes[i];
        break;
      }
    }

    // Find nearest mounted right neighbor, falling through to volume/track controls
    FocusNode? rightTarget;
    for (int i = index + 1; i < _buttonFocusNodes.length; i++) {
      if (_buttonFocusNodes[i].context != null) {
        rightTarget = _buttonFocusNodes[i];
        break;
      }
    }
    rightTarget ??= PlatformDetector.isTV()
        ? (_trackControlFocusNodes.isNotEmpty ? _trackControlFocusNodes.first : null)
        : _volumeFocusNode;

    return _handleDirectionalNavigation(event, leftTarget: leftTarget, rightTarget: rightTarget);
  }

  /// Handle key events for volume control navigation
  KeyEventResult _handleVolumeKeyEvent(FocusNode _, KeyEvent event) {
    return _handleDirectionalNavigation(
      event,
      leftTarget: _nextItemFocusNode,
      rightTarget: _trackControlFocusNodes.isNotEmpty ? _trackControlFocusNodes.first : null,
    );
  }

  void _resetSeekState() {
    _seekDirection = null;
    _seekRepeatCount = 0;
    _keyRepeatThumbnailTimer?.cancel();
    _keyRepeatThumbnailTimer = null;
    if (_showKeyRepeatThumbnail) {
      setState(() => _showKeyRepeatThumbnail = false);
    }
  }

  /// Show the timeline preview thumbnail during sustained key-repeat seeking.
  /// Arms a short timer that hides the thumbnail once repeats stop.
  void _triggerKeyRepeatThumbnail() {
    if (!_showKeyRepeatThumbnail) {
      setState(() => _showKeyRepeatThumbnail = true);
    }
    _keyRepeatThumbnailTimer?.cancel();
    _keyRepeatThumbnailTimer = Timer(_keyRepeatThumbnailTimeout, () {
      if (!mounted) return;
      setState(() => _showKeyRepeatThumbnail = false);
    });
  }

  /// Handle key events for timeline navigation
  KeyEventResult _handleTimelineKeyEvent(FocusNode _, KeyEvent event) {
    final key = event.logicalKey;

    // Handle key release: commit the accumulated scrub target with a single
    // seek (a no-op when nothing is pending) and reset progressive seek state.
    if (event is KeyUpEvent) {
      if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.arrowRight) {
        _timelineSeek.flush();
        _resetSeekState();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (!event.isActionable) {
      return KeyEventResult.ignored;
    }

    final duration = widget.player.state.duration;

    // UP arrow - hide controls and reset seek state
    if (key == LogicalKeyboardKey.arrowUp) {
      _timelineSeek.flush();
      _resetSeekState();
      widget.onHideControls?.call();
      return KeyEventResult.handled;
    }

    // DOWN arrow - move focus to play/pause button and reset seek state
    if (key == LogicalKeyboardKey.arrowDown) {
      _timelineSeek.flush();
      _resetSeekState();
      _playPauseFocusNode.requestFocus();
      widget.onFocusActivity?.call();
      return KeyEventResult.handled;
    }

    // LEFT/RIGHT for smooth scrubbing with progressive acceleration
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.arrowRight) {
      // Ignore seeking if user cannot control
      if (!_canControl) return KeyEventResult.handled;

      // Track direction change - reset if direction changes
      if (_seekDirection != key) {
        _seekDirection = key;
        _seekRepeatCount = 0;
      }
      if (event is KeyRepeatEvent) {
        _seekRepeatCount++;
        _triggerKeyRepeatThumbnail();
      }

      final isForward = key == LogicalKeyboardKey.arrowRight;
      final effectiveMultiplier = event is KeyRepeatEvent ? steppedSeekMultiplier(_seekRepeatCount) : 1.0;

      // Live TV: relative epoch-based seeking via the parent accumulator, which
      // coalesces a rapid/held burst into one transcode re-open (#1253). The
      // acceleration multiplier still grows the per-press step; the accumulator
      // sums them.
      if (_isLive && widget.onLiveSeekBy != null) {
        final stepSeconds = (widget.seekTimeSmall * effectiveMultiplier).clamp(1, 300).round();
        widget.onLiveSeekBy!(isForward ? stepSeconds : -stepSeconds);
        widget.onFocusActivity?.call();
        return KeyEventResult.handled;
      }

      if (duration.inMilliseconds <= 0) return KeyEventResult.handled;

      final baseStepMs = widget.seekTimeSmall * 1000;
      final stepMs = (baseStepMs * effectiveMultiplier).clamp(500, 120_000).toInt();
      final step = Duration(milliseconds: stepMs);

      _timelineSeek.seekBy(isForward ? step : -step);

      // Move only the preview while the key is held; commit a single seek once
      // the burst pauses (debounce) or the key is released. Firing a real seek
      // per key-repeat floods a direct/progressive stream with overlapping range
      // requests and wedges low-power devices (e.g. Fire TV Stick) in BUFFERING.
      // The player's `buffering` flag lags the key-repeat rate, so it can't gate
      // this reliably — coalescing unconditionally matches the existing transcode
      // path and cannot flood regardless of hardware.
      widget.onFocusActivity?.call();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Top bar with back button and title (always visible)
        _buildTopBar(context),
        FirstFrameGuard(
          hasFirstFrame: widget.hasFirstFrame,
          placeholder: const Expanded(child: SizedBox.shrink()),
          builder: (context) => Expanded(
            child: Column(
              children: [
                const Spacer(),
                // When content strip is visible, hide the normal controls (like mobile)
                if (!_contentStripVisible)
                  _absorbMissedClicks(
                    Column(
                      mainAxisSize: .min,
                      children: [
                        _buildBottomControlsContent(context, hasFrame: true),
                        // For floating OSD cards, place the down-arrow chapter hint
                        // cleanly below the card so it never overlaps buttons or borders.
                        if (widget.useDpadNavigation && _hasStripContent && _skinSpec.floatingOsd)
                          const Padding(
                            padding: EdgeInsets.only(top: 2, bottom: 6),
                            child: AppIcon(Symbols.keyboard_arrow_down_rounded, color: Colors.white38, size: 22),
                          ),
                      ],
                    ),
                  ),
                // Content strip (TV/dpad only) — replaces normal controls
                if (_contentStripVisible && widget.useDpadNavigation)
                  _absorbMissedClicks(
                    ContentStripPanel(
                      padding: const EdgeInsets.only(left: 8, right: 8, bottom: 8, top: 32),
                      chevron: Symbols.keyboard_arrow_up_rounded,
                      child: ContentStrip(
                        key: _contentStripKey,
                        player: widget.player,
                        chapters: widget.chapters,
                        serverId: widget.serverId,
                        canControl: _canControl,
                        showQueueTab: widget.showQueueTab,
                        onQueueItemSelected: widget.onQueueItemSelected,
                        onSeekRequested: widget.onSeekRequested,
                        onSeekCompleted: widget.onSeekCompleted,
                        useFocusNavigation: true,
                        onNavigateUp: _onContentStripNavigateUp,
                        onFocusActivity: widget.onFocusActivity,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// A bar is chrome, not video. The controls overlay behind it treats every
  /// tap no control claims as a click on the video — play/pause, fullscreen on
  /// a double click, or hiding the chrome — so a click that misses a button or
  /// the seek bar by a few pixels would act on playback (#2578). This claims
  /// those taps without acting on them; the bar's own controls sit deeper in
  /// the hit-test path and still win the gesture arena.
  Widget _absorbMissedClicks(Widget bar) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    // ignore: no-empty-block - claims taps that miss every control in the bar
    onTap: () {},
    child: bar,
  );

  Widget _buildTopBar(BuildContext _) {
    // Use global fullscreen state for padding
    return ListenableBuilder(
      listenable: FullscreenStateManager(),
      builder: (context, _) {
        // On macOS the traffic lights need clearing in normal mode; they auto-hide in fullscreen.
        final leftPadding = Platform.isMacOS ? DesktopWindowPadding.macOSLeftCurrent : 0.0;

        return _buildTopBarContent(context, leftPadding);
      },
    );
  }

  AppSkinSpec get _skinSpec =>
      AppSkinSpec.of(SettingsService.instanceOrNull?.read(SettingsService.appSkin) ?? AppSkin.classic);

  OverlayCoverArtSize get _coverArtSize =>
      SettingsService.instanceOrNull?.read(SettingsService.overlayCoverArtSize) ?? OverlayCoverArtSize.off;

  Widget _wrapSkinnedOsdPanel({
    required Widget child,
    required EdgeInsets margin,
    required EdgeInsets padding,
    double? radiusOverride,
    bool forceFloating = false,
  }) {
    final skin = _skinSpec;
    if (skin.isClassic) {
      return Padding(padding: padding, child: child);
    }

    final isFloating = forceFloating || skin.floatingOsd;
    final radius = BorderRadius.circular(radiusOverride ?? skin.osdPanelRadius);
    final useBlur = skin.blurOsd && !DevicePerformance.isReduced;
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: skin.osdSurfaceEndColor == null ? skin.osdSurfaceColor : null,
        gradient: skin.osdSurfaceEndColor != null
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [skin.osdSurfaceColor, skin.osdSurfaceEndColor!],
              )
            : null,
        borderRadius: isFloating ? radius : null,
        border: isFloating
            ? (skin.osdBorderColor != null ? Border.all(color: skin.osdBorderColor!, width: 1.1) : null)
            : (skin.osdBorderColor != null ? Border(top: BorderSide(color: skin.osdBorderColor!, width: 1)) : null),
        boxShadow: isFloating
            ? [BoxShadow(color: Colors.black.withValues(alpha: 0.48), blurRadius: 28, offset: const Offset(0, 10))]
            : null,
      ),
      child: child,
    );

    final decorated = isFloating
        ? ClipRRect(
            borderRadius: radius,
            child: useBlur
                ? BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: skin.osdBlurSigma, sigmaY: skin.osdBlurSigma),
                    child: box,
                  )
                : box,
          )
        : box;

    return Padding(padding: isFloating ? margin : EdgeInsets.zero, child: decorated);
  }

  List<Widget> _buildSkinnedCodecPills(AppSkinSpec skin) {
    final labels = buildMediaQualityLabels(widget.metadata);
    if (labels.isEmpty) return const [];
    return [
      for (var i = 0; i < labels.length; i++)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
          decoration: switch (skin.osdButtonStyle) {
            OsdButtonStyle.glass => BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 0.9),
            ),
            OsdButtonStyle.noir => BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: skin.osdAccentColor.withValues(alpha: 0.50), width: 0.9),
            ),
            OsdButtonStyle.neon => BoxDecoration(
              color: (i.isEven ? skin.osdAccentColor : (skin.osdSecondaryAccentColor ?? skin.osdAccentColor))
                  .withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: (i.isEven ? skin.osdAccentColor : (skin.osdSecondaryAccentColor ?? skin.osdAccentColor))
                    .withValues(alpha: 0.65),
                width: 1,
              ),
            ),
            OsdButtonStyle.chroma => BoxDecoration(
              color: (i.isEven ? const Color(0xFF4DD0C5) : skin.osdAccentColor).withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: (i.isEven ? const Color(0xFF4DD0C5) : skin.osdAccentColor).withValues(alpha: 0.45),
                width: 0.9,
              ),
            ),
            OsdButtonStyle.solaris => BoxDecoration(
              color: (i.isEven ? skin.osdAccentColor : (skin.osdSecondaryAccentColor ?? skin.osdAccentColor))
                  .withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: (i.isEven ? skin.osdAccentColor : (skin.osdSecondaryAccentColor ?? skin.osdAccentColor))
                    .withValues(alpha: 0.72),
                width: 1.0,
              ),
            ),
            OsdButtonStyle.classic => const BoxDecoration(),
          },
          child: Text(
            labels[i],
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.92),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ),
    ];
  }

  Widget _buildBottomInlineTitleRow(AppSkinSpec skin) {
    final item = widget.metadata;
    final itemTitle = item.title ?? t.common.unknown;
    final primaryTitle = item.grandparentTitle ?? itemTitle;
    final subtitleParts = <String>[
      if (item.parentIndex != null && item.index != null) 'S${item.parentIndex}E${item.index} • $itemTitle',
      if (item.durationMs != null && item.durationMs! > 0) formatDurationTextual(item.durationMs!),
    ];
    final codecPills = _buildSkinnedCodecPills(skin);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: .end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: .start,
              mainAxisSize: .min,
              children: [
                Text(
                  primaryTitle,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: skin.osdButtonStyle == OsdButtonStyle.noir ? 20 : 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: skin.osdButtonStyle == OsdButtonStyle.noir ? 0.6 : 0.1,
                  ),
                  maxLines: 1,
                  overflow: .ellipsis,
                ),
                if (subtitleParts.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    toBulletedString(subtitleParts),
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.72), fontSize: 13),
                    maxLines: 1,
                    overflow: .ellipsis,
                  ),
                ],
              ],
            ),
          ),
          if (codecPills.isNotEmpty) ...[
            const SizedBox(width: 12),
            Wrap(spacing: 6, runSpacing: 4, children: codecPills),
          ],
        ],
      ),
    );
  }

  Widget _buildTopBarContent(BuildContext _, double leftPadding) {
    final skin = _skinSpec;
    final isBottomHeaderSkin =
        skin.osdButtonStyle == OsdButtonStyle.noir || skin.osdButtonStyle == OsdButtonStyle.chroma;

    if (skin.compactTopPill) {
      final item = widget.metadata;
      final itemTitle = item.title ?? t.common.unknown;
      final primaryTitle = item.grandparentTitle ?? itemTitle;
      final episodeLine = item.parentIndex != null && item.index != null
          ? 'S${item.parentIndex}E${item.index} • $itemTitle'
          : (item.durationMs != null && item.durationMs! > 0 ? formatDurationTextual(item.durationMs!) : null);
      final codecPills = _buildSkinnedCodecPills(skin);
      final barRadius = skin.osdButtonStyle == OsdButtonStyle.glass ? 24.0 : 20.0;

      final floatingTopBar = _wrapSkinnedOsdPanel(
        margin: EdgeInsets.fromLTRB(leftPadding > 0 ? leftPadding : 24, 16, 24, 0),
        padding: const EdgeInsets.fromLTRB(8, 8, 20, 8),
        radiusOverride: barRadius,
        forceFloating: true,
        child: Row(
          crossAxisAlignment: .center,
          children: [
            AppBarBackButton(
              style: BackButtonStyle.video,
              onPressed: widget.onBack ?? () => Navigator.of(context).pop(true),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .start,
                children: [
                  Text(
                    primaryTitle,
                    style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700, height: 1.2),
                    maxLines: 1,
                    overflow: .ellipsis,
                  ),
                  if (episodeLine != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      episodeLine,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.76), fontSize: 13.5),
                      maxLines: 1,
                      overflow: .ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            if (codecPills.isNotEmpty) ...[
              const SizedBox(width: 14),
              Wrap(spacing: 6, runSpacing: 4, children: codecPills),
            ],
            if (_isLive && (widget.captureBuffer == null || widget.isAtLiveEdge)) ...[
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: const BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.all(Radius.circular(999)),
                ),
                child: Text(
                  t.liveTv.live,
                  style: const TextStyle(color: Colors.white, fontWeight: .bold, fontSize: 12),
                ),
              ),
            ],
            const SizedBox(width: 14),
            const SystemClock(
              style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
      return DesktopAppBarHelper.wrapWithGestureDetector(_absorbMissedClicks(floatingTopBar), opaque: true);
    }

    if (isBottomHeaderSkin) {
      final minimalTop = Padding(
        padding: EdgeInsets.fromLTRB(leftPadding > 0 ? leftPadding : 16, 12, 24, 0),
        child: Row(
          children: [
            AppBarBackButton(
              style: BackButtonStyle.video,
              onPressed: widget.onBack ?? () => Navigator.of(context).pop(true),
            ),
            const Spacer(),
            if (_isLive && (widget.captureBuffer == null || widget.isAtLiveEdge)) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: const BoxDecoration(color: Colors.red, borderRadius: BorderRadius.all(Radius.circular(4))),
                child: Text(
                  t.liveTv.live,
                  style: const TextStyle(color: Colors.white, fontWeight: .bold, fontSize: 12),
                ),
              ),
              const SizedBox(width: 10),
            ],
            const SystemClock(
              style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
      return DesktopAppBarHelper.wrapWithGestureDetector(_absorbMissedClicks(minimalTop), opaque: true);
    }

    final headerRow = Row(
      children: [
        Expanded(
          child: VideoControlsHeader(
            metadata: widget.metadata,
            style: Platform.isMacOS ? VideoHeaderStyle.singleLine : VideoHeaderStyle.multiLine,
            onBack: widget.onBack,
            onCancelAutoHide: widget.onCancelAutoHide,
            onStartAutoHide: widget.onStartAutoHide,
          ),
        ),
        if (_isLive && (widget.captureBuffer == null || widget.isAtLiveEdge)) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: const BoxDecoration(color: Colors.red, borderRadius: BorderRadius.all(Radius.circular(4))),
            child: Text(
              t.liveTv.live,
              style: const TextStyle(color: Colors.white, fontWeight: .bold, fontSize: 12),
            ),
          ),
        ],
      ],
    );

    final topBar = Padding(
      padding: .only(left: leftPadding, right: 16),
      child: headerRow,
    );

    return DesktopAppBarHelper.wrapWithGestureDetector(_absorbMissedClicks(topBar), opaque: true);
  }

  Widget _buildBottomControlsContent(BuildContext _, {required bool hasFrame}) {
    final canInteract = _canControl && hasFrame;
    final skin = _skinSpec;
    final coverArtSize = _coverArtSize;
    final showInlineHeader = skin.osdButtonStyle == OsdButtonStyle.noir || skin.osdButtonStyle == OsdButtonStyle.chroma;
    final controlsColumn = Column(
      mainAxisSize: .min,
      children: [
        if (showInlineHeader) _buildBottomInlineTitleRow(skin),
        if (_isLive && widget.captureBuffer != null) ...[
          LiveTimelineBar(
            player: widget.player,
            captureBuffer: widget.captureBuffer!,
            epochForPosition: widget.liveEpochForPosition!,
            isAtLiveEdge: widget.isAtLiveEdge,
            onSeekEnd: widget.onLiveSeek,
            horizontalLayout: true,
            focusNode: _timelineFocusNode,
            onKeyEvent: _handleTimelineKeyEvent,
            onFocusChange: _onFocusChange,
            enabled: canInteract,
          ),
          const SizedBox(height: 12),
        ] else if (!_isLive) ...[
          VideoTimelineBar(
            player: widget.player,
            chapters: widget.chapters,
            chaptersLoaded: widget.chaptersLoaded,
            showChapterMarkersOnTimeline: widget.showChapterMarkersOnTimeline,
            onSeek: widget.onSeek,
            onSeekEnd: widget.onSeekEnd,
            onScrubStart: widget.onScrubStart,
            onScrubEnd: widget.onScrubEnd,
            horizontalLayout: true,
            focusNode: _timelineFocusNode,
            onKeyEvent: _handleTimelineKeyEvent,
            onFocusChange: _onFocusChange,
            enabled: canInteract,
            thumbnailDataBuilder: widget.thumbnailDataBuilder,
            showKeyRepeatThumbnail: _showKeyRepeatThumbnail,
            previewPosition: _timelineSeek.pendingPosition,
          ),
          const SizedBox(height: 12),
        ],
        Focus(
          onFocusChange: _onButtonRowFocusChange,
          skipTraversal: true,
          child: Row(
            children: [
              if (!_isLive) ...[
                Opacity(
                  opacity: _canControl ? 1.0 : 0.5,
                  child: _buildFocusableButton(
                    focusNode: _prevItemFocusNode,
                    index: 0,
                    icon: Symbols.skip_previous_rounded,
                    color: widget.onPrevious != null && _canControl ? Colors.white : Colors.white54,
                    onPressed: _canControl ? widget.onPrevious : null,
                    semanticLabel: t.videoControls.previousButton,
                  ),
                ),
                // Previous chapter
                StreamBuilder<String?>(
                  stream: _previousChapterLabelStream,
                  initialData: _getPreviousChapterLabel(widget.player.state.position),
                  builder: (context, prevLabelSnapshot) {
                    return Opacity(
                      opacity: _canControl ? 1.0 : 0.5,
                      child: _buildFocusableButton(
                        focusNode: _prevChapterFocusNode,
                        index: 1,
                        icon: Symbols.fast_rewind_rounded,
                        color: widget.chapters.isNotEmpty && _canControl ? Colors.white : Colors.white54,
                        onPressed: _canControl && widget.chapters.isNotEmpty ? widget.onSeekToPreviousChapter : null,
                        semanticLabel: t.videoControls.previousChapterButton,
                        tooltip: prevLabelSnapshot.data,
                      ),
                    );
                  },
                ),
              ],
              if (!_isLive || widget.captureBuffer != null) ...[
                // Skip backward
                Opacity(
                  opacity: _canControl ? 1.0 : 0.5,
                  child: _buildFocusableButton(
                    focusNode: _skipBackFocusNode,
                    index: 2,
                    icon: widget.getReplayIcon(widget.seekTimeSmall),
                    onPressed: _canControl ? widget.onSeekBackward : null,
                    semanticLabel: t.videoControls.seekBackwardButton(seconds: widget.seekTimeSmall),
                  ),
                ),
              ],
              // Play/Pause
              Opacity(
                opacity: _canControl ? 1.0 : 0.5,
                child: PlayPauseStreamBuilder(
                  player: widget.player,
                  builder: (context, isPlaying) {
                    return _buildFocusableButton(
                      focusNode: _playPauseFocusNode,
                      index: 3,
                      icon: isPlaying ? Symbols.pause_rounded : Symbols.play_arrow_rounded,
                      iconSize: 32,
                      isPrimaryHero: true,
                      onPressed: _canControl ? widget.onPlayPause : null,
                      semanticLabel: isPlaying ? t.videoControls.pauseButton : t.videoControls.playButton,
                    );
                  },
                ),
              ),
              if (!_isLive || widget.captureBuffer != null) ...[
                // Skip forward
                Opacity(
                  opacity: _canControl ? 1.0 : 0.5,
                  child: _buildFocusableButton(
                    focusNode: _skipForwardFocusNode,
                    index: 4,
                    icon: widget.getForwardIcon(widget.seekTimeSmall),
                    onPressed: _canControl ? widget.onSeekForward : null,
                    semanticLabel: t.videoControls.seekForwardButton(seconds: widget.seekTimeSmall),
                  ),
                ),
              ],
              if (!_isLive) ...[
                // Next chapter
                StreamBuilder<String?>(
                  stream: _nextChapterLabelStream,
                  initialData: _getNextChapterLabel(widget.player.state.position),
                  builder: (context, nextLabelSnapshot) {
                    return Opacity(
                      opacity: _canControl ? 1.0 : 0.5,
                      child: _buildFocusableButton(
                        focusNode: _nextChapterFocusNode,
                        index: 5,
                        icon: Symbols.fast_forward_rounded,
                        color: widget.chapters.isNotEmpty && _canControl ? Colors.white : Colors.white54,
                        onPressed: _canControl && widget.chapters.isNotEmpty ? widget.onSeekToNextChapter : null,
                        semanticLabel: t.videoControls.nextChapterButton,
                        tooltip: nextLabelSnapshot.data,
                      ),
                    );
                  },
                ),
                // Next item
                Opacity(
                  opacity: _canControl ? 1.0 : 0.5,
                  child: _buildFocusableButton(
                    focusNode: _nextItemFocusNode,
                    index: 6,
                    icon: Symbols.skip_next_rounded,
                    color: widget.onNext != null && _canControl ? Colors.white : Colors.white54,
                    onPressed: _canControl ? widget.onNext : null,
                    semanticLabel: t.videoControls.nextButton,
                  ),
                ),
              ],
              // Live TV: Go to Live, only while time-shifted behind the live
              // edge. A labelled pill, since no glyph names this action and
              // a tooltip never shows under D-pad focus. It takes the slot
              // VOD gives the finish time, so a long translation ellipsizes
              // instead of overflowing the row.
              // VOD: finish time, faded when too narrow.
              if (_isLive)
                Expanded(
                  child: widget.captureBuffer != null && !widget.isAtLiveEdge && widget.onJumpToLive != null
                      ? Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: _buildFocusableButton(
                            focusNode: _goToLiveFocusNode,
                            index: 7,
                            icon: Symbols.fiber_manual_record_rounded,
                            iconSize: 12,
                            label: t.liveTv.goToLive,
                            onPressed: _canControl ? widget.onJumpToLive : null,
                            semanticLabel: t.liveTv.goToLive,
                          ),
                        )
                      : const SizedBox.shrink(),
                )
              else
                Expanded(
                  child: FinishTimeBuilder(
                    player: widget.player,
                    builder: (context, finishTime) {
                      if (finishTime == null) return const SizedBox.shrink();

                      final text = t.videoControls.endsAt(
                        time: formatClockTime(finishTime, is24Hour: MediaQuery.alwaysUse24HourFormatOf(context)),
                      );
                      const style = TextStyle(color: Colors.white70, fontSize: 13);

                      return Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(text, style: style, maxLines: 1, softWrap: false, overflow: .fade),
                      );
                    },
                  ),
                ),
              // Volume control (hidden on TV — hardware handles volume)
              if (!PlatformDetector.isTV()) ...[
                VolumeControl(
                  volumeController: widget.volumeController,
                  focusNode: _volumeFocusNode,
                  onKeyEvent: _handleVolumeKeyEvent,
                  onFocusChange: _onFocusChange,
                  onFocusActivity: widget.onFocusActivity,
                ),
                const SizedBox(width: 16),
              ],
              // Audio track, subtitle, and chapter controls
              TrackChapterControls(
                player: widget.player,
                chapters: widget.chapters,
                chaptersLoaded: widget.chaptersLoaded,
                trackControlsState: _trackControlsState,
                onSeekRequested: widget.onSeekRequested,
                onSeekCompleted: widget.onSeekCompleted,
                focusNodes: _trackControlFocusNodes,
                onFocusChange: _onFocusChange,
                onNavigateLeft: navigateFromTrackToVolume,
                onNavigateUp: () {
                  _timelineFocusNode.requestFocus();
                  widget.onFocusActivity?.call();
                },
                onNavigateDown: () {
                  if (widget.useDpadNavigation && _hasStripContent) {
                    _showContentStrip();
                  }
                },
                hideChaptersAndQueue: widget.useDpadNavigation && _hasStripContent,
              ),
            ],
          ),
        ),
      ],
    );

    final content = coverArtSize == OverlayCoverArtSize.off
        ? controlsColumn
        : Row(
            crossAxisAlignment: .end,
            children: [
              OverlayCoverArt(
                metadata: widget.metadata,
                serverId: widget.serverId,
                size: coverArtSize,
                skinSpec: skin,
                margin: const EdgeInsets.only(right: 18),
              ),
              Expanded(child: controlsColumn),
            ],
          );

    final hasBottomHint = widget.useDpadNavigation && _hasStripContent;
    final showDockedBottomHint = hasBottomHint && !skin.floatingOsd;
    final panelChild = showDockedBottomHint
        ? Column(
            mainAxisSize: .min,
            children: [
              content,
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: AppIcon(Symbols.keyboard_arrow_down_rounded, color: Colors.white38, size: 22),
              ),
            ],
          )
        : content;

    return _wrapSkinnedOsdPanel(
      margin: EdgeInsets.fromLTRB(24, 0, 24, hasBottomHint ? 4 : 18),
      padding: skin.floatingOsd
          ? const EdgeInsets.symmetric(horizontal: 20, vertical: 14)
          : EdgeInsets.fromLTRB(24, 16, 24, showDockedBottomHint ? 6 : 16),
      child: panelChild,
    );
  }

  /// Returns the label of the next chapter the user would seek to, or null.
  String? _getNextChapterLabel(Duration position) {
    final index = MediaChapter.seekTargetIndex(position, widget.chapters, forward: true);
    return index == null ? null : widget.chapters[index].label;
  }

  /// Returns the label of the previous chapter the user would seek to, or null.
  String? _getPreviousChapterLabel(Duration position) {
    final index = MediaChapter.seekTargetIndex(position, widget.chapters, forward: false);
    return index == null ? null : widget.chapters[index].label;
  }

  Widget _buildFocusableButton({
    required FocusNode focusNode,
    required int index,
    required IconData icon,
    required VoidCallback? onPressed,
    required String semanticLabel,
    Color color = Colors.white,
    double iconSize = 24,
    bool isPrimaryHero = false,
    String? tooltip,
    String? label,
  }) {
    return VideoControlButton(
      icon: icon,
      iconSize: iconSize,
      color: color,
      isPrimaryHero: isPrimaryHero,
      tooltip: tooltip,
      label: label,
      semanticLabel: semanticLabel,
      focusNode: focusNode,
      onKeyEvent: (node, event) => _handleButtonKeyEvent(node, event, index),
      onFocusChange: _onFocusChange,
      onPressed: onPressed,
    );
  }
}
