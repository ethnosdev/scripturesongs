import 'package:flutter_test/flutter_test.dart';
import 'package:scripturesongs/models/catalog_models.dart';
import 'package:scripturesongs/models/lyrics_models.dart';
import 'package:scripturesongs/ui/theme/book_cover_theme.dart';

void main() {
  group('SyncedLyrics.activeIndexAt', () {
    final lyrics = SyncedLyrics.fromJson({
      'versionId': 'test_v1',
      'trackId': 'test',
      'reference': 'Philippians 1:1',
      'lines': [
        {'startMs': 5000, 'endMs': 8000, 'text': 'servants of Christ Jesus,'},
        {'startMs': 0, 'endMs': 5000, 'text': '', 'isInstrumental': true},
        {'startMs': 2500, 'endMs': 5000, 'text': 'Paul and Timothy,'},
        {'startMs': 8500, 'endMs': 12000, 'text': 'To all the saints'},
      ],
    });

    test('sorts lines ascending by startMs', () {
      expect(lyrics.lines.map((l) => l.startMs), [0, 2500, 5000, 8500]);
    });

    test('returns -1 when empty or before first line', () {
      final empty = SyncedLyrics(
        versionId: 'empty',
        trackId: 't',
        reference: 'r',
        lines: const [],
      );
      expect(empty.activeIndexAt(const Duration(seconds: 5)), -1);

      final delayed = SyncedLyrics(
        versionId: 'delayed',
        trackId: 't',
        reference: 'r',
        lines: const [LyricLine(startMs: 3000, text: 'Hello')],
      );
      expect(delayed.activeIndexAt(const Duration(milliseconds: 2999)), -1);
      expect(delayed.activeIndexAt(const Duration(milliseconds: 3000)), 0);
    });

    test('resolves exact boundaries and mid-phrase positions', () {
      expect(lyrics.activeIndexAt(Duration.zero), 0);
      expect(lyrics.activeIndexAt(const Duration(milliseconds: 2499)), 0);
      expect(lyrics.activeIndexAt(const Duration(milliseconds: 2500)), 1);
      expect(lyrics.activeIndexAt(const Duration(milliseconds: 4999)), 1);
      expect(lyrics.activeIndexAt(const Duration(milliseconds: 5000)), 2);
      expect(lyrics.activeIndexAt(const Duration(milliseconds: 8499)), 2);
      expect(lyrics.activeIndexAt(const Duration(milliseconds: 8500)), 3);
      expect(lyrics.activeIndexAt(const Duration(seconds: 90)), 3);
    });
  });

  group('BookCoverTheme', () {
    test('returns curated palettes for built-in books and favorites', () {
      final phil = BookCoverTheme.forCollectionId('philippians');
      final john = BookCoverTheme.forCollectionId('1john');
      final jude = BookCoverTheme.forCollectionId('jude');
      final favs = BookCoverTheme.forCollectionId('favorites');

      expect(phil.motif, BookCoverMotif.arch);
      expect(john.motif, BookCoverMotif.compass);
      expect(jude.motif, BookCoverMotif.botanical);
      expect(favs.motif, BookCoverMotif.seal);
      expect(phil.primary, isNot(equals(john.primary)));
    });

    test('provides deterministic fallback palettes for unknown books', () {
      final a1 = BookCoverTheme.forCollectionId('genesis');
      final a2 = BookCoverTheme.forCollectionId('genesis');
      final b = BookCoverTheme.forCollectionId('revelation');

      expect(a1.primary, a2.primary);
      expect(a1.motif, a2.motif);
      expect(a1.foil, a2.foil);
      expect(b.primary, isNotNull);
    });

    test('applies optional accent hex and motif overrides from catalog JSON', () {
      final col = Collection.fromJson({
        'id': 'psalms',
        'title': 'Psalms',
        'subtitle': 'Songs of Praise',
        'style': {'accent': '#334455', 'motif': 'horizon'},
        'tracks': [],
      });

      final palette = BookCoverTheme.forCollection(col);
      expect(palette.primary.toARGB32(), 0xFF334455);
      expect(palette.motif, BookCoverMotif.horizon);
      expect(col.subtitle, 'Songs of Praise');
    });
  });
}
