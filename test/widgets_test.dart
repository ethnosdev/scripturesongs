import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripturesongs/models/lyrics_models.dart';
import 'package:scripturesongs/services/audio_manager.dart';
import 'package:scripturesongs/ui/player/synced_lyrics_view.dart';
import 'package:scripturesongs/ui/theme/app_theme.dart';
import 'package:scripturesongs/ui/theme/book_cover_theme.dart';
import 'package:scripturesongs/ui/widgets/book_cover_card.dart';

void main() {
  testWidgets('SyncedLyricsView renders lines and triggers tap-to-seek', (
    tester,
  ) async {
    final progress = ValueNotifier(
      ProgressBarState(
        current: const Duration(milliseconds: 3000),
        buffered: Duration.zero,
        total: const Duration(seconds: 60),
      ),
    );
    Duration? soughtTo;

    final lyrics = SyncedLyrics(
      versionId: 'v1',
      trackId: 't1',
      reference: 'Philippians 1:1-2',
      lines: const [
        LyricLine(startMs: 0, endMs: 2500, text: '', isInstrumental: true),
        LyricLine(startMs: 2500, endMs: 5500, text: 'Paul and Timothy,'),
        LyricLine(startMs: 5500, endMs: 9000, text: 'servants of Christ Jesus,'),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 600,
            child: SyncedLyricsView(
              lyrics: lyrics,
              progressListenable: progress,
              onSeek: (d) => soughtTo = d,
              enableBlur: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Paul and Timothy,'), findsOneWidget);
    expect(find.text('servants of Christ Jesus,'), findsOneWidget);

    await tester.tap(find.text('servants of Christ Jesus,'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(soughtTo, const Duration(milliseconds: 5500));

    progress.dispose();
  });

  testWidgets('BookCoverCard renders across micro, card, and hero sizes', (
    tester,
  ) async {
    final palette = BookCoverTheme.forCollectionId('philippians');

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Column(
            children: [
              BookCoverCard(
                title: 'Philippians',
                palette: palette,
                size: BookCoverSize.micro,
              ),
              SizedBox(
                width: 180,
                child: BookCoverCard(
                  title: 'Philippians',
                  subtitle: 'Epistle of Joy',
                  eyebrow: '20 songs',
                  palette: palette,
                  size: BookCoverSize.card,
                ),
              ),
              BookCoverCard(
                title: 'Philippians',
                subtitle: 'Epistle of Joy',
                palette: palette,
                size: BookCoverSize.hero,
                width: 200,
                height: 250,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('P'), findsOneWidget);
    expect(find.text('Philippians'), findsNWidgets(2));
    expect(find.text('EPISTLE OF JOY'), findsNWidgets(2));
  });

  testWidgets(
    'AnimatedSwitcher deduplication prevents duplicate keys on rapid A->B->A switch',
    (tester) async {
      // Mirrors NowPlayingView's AnimatedSwitcher.layoutBuilder contract.
      Widget buildSwitcher(Widget child) {
        return MaterialApp(
          home: Scaffold(
            body: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              layoutBuilder: (currentChild, previousChildren) {
                final seenKeys = <Key>{};
                if (currentChild?.key != null) {
                  seenKeys.add(currentChild!.key!);
                }
                final uniquePrevious = <Widget>[];
                for (final prev in previousChildren.reversed) {
                  final key = prev.key;
                  if (key != null && !seenKeys.add(key)) continue;
                  uniquePrevious.add(prev);
                }
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    ...uniquePrevious.reversed,
                    if (currentChild != null) currentChild,
                  ],
                );
              },
              child: child,
            ),
          ),
        );
      }

      await tester.pumpWidget(
        buildSwitcher(const Text('Lyrics', key: ValueKey('lyrics_t1_v1'))),
      );
      await tester.pump(const Duration(milliseconds: 50));

      await tester.pumpWidget(
        buildSwitcher(const Text('Cover', key: ValueKey('cover_t1'))),
      );
      await tester.pump(const Duration(milliseconds: 50));

      // Switch back before 350ms outgoing transition finishes.
      await tester.pumpWidget(
        buildSwitcher(const Text('Lyrics', key: ValueKey('lyrics_t1_v1'))),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SyncedLyricsView anticipation highlights next line slightly before startMs',
    (tester) async {
      // At 5200ms with 350ms anticipation, effective lookup time is 5550ms ->
      // line at 5500ms should already be active (scale 1.0, opacity 1.0).
      final progress = ValueNotifier(
        ProgressBarState(
          current: const Duration(milliseconds: 5200),
          buffered: Duration.zero,
          total: const Duration(seconds: 60),
        ),
      );
      Duration? soughtTo;

      final lyrics = SyncedLyrics(
        versionId: 'v1',
        trackId: 't1',
        reference: 'Philippians 1:1-2',
        lines: const [
          LyricLine(startMs: 2500, endMs: 5500, text: 'Paul and Timothy,'),
          LyricLine(
            startMs: 5500,
            endMs: 9000,
            text: 'servants of Christ Jesus,',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 600,
              child: SyncedLyricsView(
                lyrics: lyrics,
                progressListenable: progress,
                onSeek: (d) => soughtTo = d,
                enableBlur: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scales = tester
          .widgetList<AnimatedScale>(find.byType(AnimatedScale))
          .toList();
      // Line 0 is now past/adjacent (0.86); line 1 is already active (1.0).
      expect(scales[0].scale, closeTo(0.86, 0.001));
      expect(scales[1].scale, closeTo(1.0, 0.001));

      // Tap-to-seek still jumps to exact vocal onset (5500ms), not shifted.
      await tester.tap(find.text('servants of Christ Jesus,'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(soughtTo, const Duration(milliseconds: 5500));

      progress.dispose();
    },
  );

  testWidgets(
    'SyncedLyricsView Sync to current accurately centers active line after scrolling far away',
    (tester) async {
      final lines = List.generate(40, (i) {
        final isLong = i % 2 == 0;
        return LyricLine(
          startMs: i * 4000,
          endMs: (i + 1) * 4000,
          text: isLong
              ? 'Line $i: A much longer wrapped scripture verse that spans multiple lines to expose height drift'
              : 'Line $i short',
        );
      });
      const activeIndex = 25;
      final progress = ValueNotifier(
        ProgressBarState(
          current: const Duration(milliseconds: activeIndex * 4000 + 500),
          buffered: Duration.zero,
          total: const Duration(seconds: 160),
        ),
      );

      final lyrics = SyncedLyrics(
        versionId: 'v_long',
        trackId: 't_long',
        reference: 'Test 1:1-40',
        lines: lines,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                height: 500,
                child: SyncedLyricsView(
                  lyrics: lyrics,
                  progressListenable: progress,
                  onSeek: (_) {},
                  enableBlur: false,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final viewRect = tester.getRect(find.byType(SyncedLyricsView));
      final activeFinder = find.text('Line $activeIndex short');

      // Scroll far back to the top via drag so the "Sync to current" pill appears.
      final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
      await tester.drag(find.byType(SyncedLyricsView), const Offset(0, 400));
      await tester.pump();
      scrollable.position.jumpTo(0.0);
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Sync to current'), findsOneWidget);

      await tester.tap(find.text('Sync to current'));
      await tester.pumpAndSettle();

      final activeRect = tester.getRect(activeFinder);
      expect(
        (activeRect.center.dy - viewRect.center.dy).abs(),
        lessThan(2.0),
      );

      progress.dispose();
    },
  );
}
