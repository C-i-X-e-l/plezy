import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:plezy/i18n/strings.g.dart';
import 'package:plezy/media/media_source_info.dart';
import 'package:plezy/media/media_version.dart';
import 'package:plezy/services/settings_service.dart';
import 'package:plezy/services/video_volume_controller.dart';
import 'package:plezy/watch_together/providers/watch_together_provider.dart';
import 'package:plezy/widgets/video_controls/desktop_video_controls.dart';
import 'package:plezy/widgets/video_controls/models/track_controls_state.dart';
import 'package:plezy/widgets/video_controls/video_control_button.dart';
import 'package:plezy/widgets/video_controls/widgets/video_timeline_bar.dart';
import 'package:provider/provider.dart';

import '../test_helpers/media_items.dart';
import '../test_helpers/prefs.dart';
import '../test_helpers/theme.dart';
import '../test_helpers/watch_together_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const longMovieTitle = 'The Lord of the Rings: The Fellowship of the Ring';

  testWidgets('all skins lay out top title generously and place chapter arrow below all controls', (tester) async {
    LocaleSettings.setLocaleSync(AppLocale.en);
    await initializeDateFormatting('en');
    tester.view.physicalSize = const Size(960, 540);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final chapters = [
      MediaChapter(id: 0, title: 'Prologue', startTimeOffset: 0, endTimeOffset: 300000),
      MediaChapter(id: 1, title: 'Concerning Hobbits', startTimeOffset: 300000, endTimeOffset: 600000),
    ];

    for (final skin in AppSkin.values) {
      resetSharedPreferencesForTest();
      SettingsService.resetForTesting();
      final prefs = await SettingsService.getInstance();
      await prefs.write(SettingsService.appSkin, skin);
      await prefs.write(SettingsService.overlayCoverArtSize, OverlayCoverArtSize.medium);

      final player = FakeSyncPlayer();
      final volume = VideoVolumeController(player: player, settings: prefs, initialVolume: 100);
      final watchTogether = WatchTogetherProvider();

      final metadata = testMediaItem(
        id: 'lotr',
        title: longMovieTitle,
        durationMs: 10680000,
        thumbPath: 'https://example.com/poster.jpg',
        mediaVersions: const [MediaVersion(id: 'v1', videoResolution: '4k')],
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<WatchTogetherProvider>.value(
          value: watchTogether,
          child: MaterialApp(
            theme: ThemeData(extensions: const [testMonoTokens]),
            home: Scaffold(
              body: SizedBox(
                width: 960,
                height: 540,
                child: DesktopVideoControls(
                  useDpadNavigation: true,
                  player: player,
                  volumeController: volume,
                  metadata: metadata,
                  onPlayPause: () {},
                  onPrevious: () {},
                  onNext: () {},
                  chapters: chapters,
                  chaptersLoaded: true,
                  seekTimeSmall: 10,
                  onSeekToPreviousChapter: () {},
                  onSeekToNextChapter: () {},
                  onSeek: (_) {},
                  onSeekEnd: (_) {},
                  getReplayIcon: (_) => Symbols.replay_10_rounded,
                  getForwardIcon: (_) => Symbols.forward_10_rounded,
                  trackControlsState: const TrackControlsState(canControl: true),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final titleFinder = find.text(longMovieTitle);
      expect(titleFinder, findsOneWidget, reason: 'skin=$skin should show title');
      final titleRect = tester.getRect(titleFinder);

      final arrowFinder = find.byIcon(Symbols.keyboard_arrow_down_rounded);
      expect(arrowFinder, findsOneWidget, reason: 'skin=$skin should show down arrow chapter hint');
      final arrowRect = tester.getRect(arrowFinder);

      final timelineFinder = find.byType(VideoTimelineBar);
      expect(timelineFinder, findsOneWidget, reason: 'skin=$skin should show timeline bar');
      final timelineRect = tester.getRect(timelineFinder);

      final buttons = find.byType(VideoControlButton);
      var maxButtonBottom = 0.0;
      var minButtonTop = double.infinity;
      for (final element in buttons.evaluate()) {
        final box = element.renderObject! as RenderBox;
        final rect = box.localToGlobal(Offset.zero) & box.size;
        if (rect.bottom > maxButtonBottom) {
          maxButtonBottom = rect.bottom;
        }
        if (rect.top < minButtonTop) {
          minButtonTop = rect.top;
        }
        expect(
          rect.overlaps(arrowRect),
          isFalse,
          reason: 'skin=$skin button $rect must not overlap chapter arrow $arrowRect',
        );
        expect(
          rect.overlaps(timelineRect),
          isFalse,
          reason: 'skin=$skin button $rect must not overlap timeline $timelineRect',
        );
      }

      expect(
        minButtonTop,
        greaterThanOrEqualTo(timelineRect.bottom + 8),
        reason: 'skin=$skin timeline $timelineRect should sit cleanly above play/transport buttons (top=$minButtonTop)',
      );

      expect(
        titleRect.width,
        greaterThan(500),
        reason: 'skin=$skin title should have generous horizontal width, got $titleRect',
      );
      expect(
        arrowRect.top,
        greaterThanOrEqualTo(maxButtonBottom),
        reason: 'skin=$skin chapter arrow $arrowRect should sit below all buttons (bottom=$maxButtonBottom)',
      );

      await tester.pumpWidget(const SizedBox.shrink());
      volume.dispose();
      watchTogether.dispose();
      await player.dispose();
    }
  });
}
