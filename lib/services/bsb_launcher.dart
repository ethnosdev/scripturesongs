import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// Metadata for a canonical book of the Bible used for parsing references and
/// generating BSB deep links and Bible Hub fallback URLs.
class _BibleBook {
  final int id;
  final String name;
  final int chapters;
  final String bibleHubSlug;

  const _BibleBook({
    required this.id,
    required this.name,
    required this.chapters,
    required this.bibleHubSlug,
  });
}

const List<_BibleBook> _canonicalBooks = [
  _BibleBook(id: 1, name: 'Genesis', chapters: 50, bibleHubSlug: 'genesis'),
  _BibleBook(id: 2, name: 'Exodus', chapters: 40, bibleHubSlug: 'exodus'),
  _BibleBook(id: 3, name: 'Leviticus', chapters: 27, bibleHubSlug: 'leviticus'),
  _BibleBook(id: 4, name: 'Numbers', chapters: 36, bibleHubSlug: 'numbers'),
  _BibleBook(
    id: 5,
    name: 'Deuteronomy',
    chapters: 34,
    bibleHubSlug: 'deuteronomy',
  ),
  _BibleBook(id: 6, name: 'Joshua', chapters: 24, bibleHubSlug: 'joshua'),
  _BibleBook(id: 7, name: 'Judges', chapters: 21, bibleHubSlug: 'judges'),
  _BibleBook(id: 8, name: 'Ruth', chapters: 4, bibleHubSlug: 'ruth'),
  _BibleBook(id: 9, name: '1 Samuel', chapters: 31, bibleHubSlug: '1_samuel'),
  _BibleBook(id: 10, name: '2 Samuel', chapters: 24, bibleHubSlug: '2_samuel'),
  _BibleBook(id: 11, name: '1 Kings', chapters: 22, bibleHubSlug: '1_kings'),
  _BibleBook(id: 12, name: '2 Kings', chapters: 25, bibleHubSlug: '2_kings'),
  _BibleBook(
    id: 13,
    name: '1 Chronicles',
    chapters: 29,
    bibleHubSlug: '1_chronicles',
  ),
  _BibleBook(
    id: 14,
    name: '2 Chronicles',
    chapters: 36,
    bibleHubSlug: '2_chronicles',
  ),
  _BibleBook(id: 15, name: 'Ezra', chapters: 10, bibleHubSlug: 'ezra'),
  _BibleBook(id: 16, name: 'Nehemiah', chapters: 13, bibleHubSlug: 'nehemiah'),
  _BibleBook(id: 17, name: 'Esther', chapters: 10, bibleHubSlug: 'esther'),
  _BibleBook(id: 18, name: 'Job', chapters: 42, bibleHubSlug: 'job'),
  _BibleBook(id: 19, name: 'Psalms', chapters: 150, bibleHubSlug: 'psalms'),
  _BibleBook(id: 20, name: 'Proverbs', chapters: 31, bibleHubSlug: 'proverbs'),
  _BibleBook(
    id: 21,
    name: 'Ecclesiastes',
    chapters: 12,
    bibleHubSlug: 'ecclesiastes',
  ),
  _BibleBook(
    id: 22,
    name: 'Song of Solomon',
    chapters: 8,
    bibleHubSlug: 'song_of_solomon',
  ),
  _BibleBook(id: 23, name: 'Isaiah', chapters: 66, bibleHubSlug: 'isaiah'),
  _BibleBook(id: 24, name: 'Jeremiah', chapters: 52, bibleHubSlug: 'jeremiah'),
  _BibleBook(
    id: 25,
    name: 'Lamentations',
    chapters: 5,
    bibleHubSlug: 'lamentations',
  ),
  _BibleBook(id: 26, name: 'Ezekiel', chapters: 48, bibleHubSlug: 'ezekiel'),
  _BibleBook(id: 27, name: 'Daniel', chapters: 12, bibleHubSlug: 'daniel'),
  _BibleBook(id: 28, name: 'Hosea', chapters: 14, bibleHubSlug: 'hosea'),
  _BibleBook(id: 29, name: 'Joel', chapters: 3, bibleHubSlug: 'joel'),
  _BibleBook(id: 30, name: 'Amos', chapters: 9, bibleHubSlug: 'amos'),
  _BibleBook(id: 31, name: 'Obadiah', chapters: 1, bibleHubSlug: 'obadiah'),
  _BibleBook(id: 32, name: 'Jonah', chapters: 4, bibleHubSlug: 'jonah'),
  _BibleBook(id: 33, name: 'Micah', chapters: 7, bibleHubSlug: 'micah'),
  _BibleBook(id: 34, name: 'Nahum', chapters: 3, bibleHubSlug: 'nahum'),
  _BibleBook(id: 35, name: 'Habakkuk', chapters: 3, bibleHubSlug: 'habakkuk'),
  _BibleBook(
    id: 36,
    name: 'Zephaniah',
    chapters: 3,
    bibleHubSlug: 'zephaniah',
  ),
  _BibleBook(id: 37, name: 'Haggai', chapters: 2, bibleHubSlug: 'haggai'),
  _BibleBook(
    id: 38,
    name: 'Zechariah',
    chapters: 14,
    bibleHubSlug: 'zechariah',
  ),
  _BibleBook(id: 39, name: 'Malachi', chapters: 4, bibleHubSlug: 'malachi'),
  _BibleBook(id: 40, name: 'Matthew', chapters: 28, bibleHubSlug: 'matthew'),
  _BibleBook(id: 41, name: 'Mark', chapters: 16, bibleHubSlug: 'mark'),
  _BibleBook(id: 42, name: 'Luke', chapters: 24, bibleHubSlug: 'luke'),
  _BibleBook(id: 43, name: 'John', chapters: 21, bibleHubSlug: 'john'),
  _BibleBook(id: 44, name: 'Acts', chapters: 28, bibleHubSlug: 'acts'),
  _BibleBook(id: 45, name: 'Romans', chapters: 16, bibleHubSlug: 'romans'),
  _BibleBook(
    id: 46,
    name: '1 Corinthians',
    chapters: 16,
    bibleHubSlug: '1_corinthians',
  ),
  _BibleBook(
    id: 47,
    name: '2 Corinthians',
    chapters: 13,
    bibleHubSlug: '2_corinthians',
  ),
  _BibleBook(id: 48, name: 'Galatians', chapters: 6, bibleHubSlug: 'galatians'),
  _BibleBook(id: 49, name: 'Ephesians', chapters: 6, bibleHubSlug: 'ephesians'),
  _BibleBook(
    id: 50,
    name: 'Philippians',
    chapters: 4,
    bibleHubSlug: 'philippians',
  ),
  _BibleBook(
    id: 51,
    name: 'Colossians',
    chapters: 4,
    bibleHubSlug: 'colossians',
  ),
  _BibleBook(
    id: 52,
    name: '1 Thessalonians',
    chapters: 5,
    bibleHubSlug: '1_thessalonians',
  ),
  _BibleBook(
    id: 53,
    name: '2 Thessalonians',
    chapters: 3,
    bibleHubSlug: '2_thessalonians',
  ),
  _BibleBook(id: 54, name: '1 Timothy', chapters: 6, bibleHubSlug: '1_timothy'),
  _BibleBook(id: 55, name: '2 Timothy', chapters: 4, bibleHubSlug: '2_timothy'),
  _BibleBook(id: 56, name: 'Titus', chapters: 3, bibleHubSlug: 'titus'),
  _BibleBook(id: 57, name: 'Philemon', chapters: 1, bibleHubSlug: 'philemon'),
  _BibleBook(id: 58, name: 'Hebrews', chapters: 13, bibleHubSlug: 'hebrews'),
  _BibleBook(id: 59, name: 'James', chapters: 5, bibleHubSlug: 'james'),
  _BibleBook(id: 60, name: '1 Peter', chapters: 5, bibleHubSlug: '1_peter'),
  _BibleBook(id: 61, name: '2 Peter', chapters: 3, bibleHubSlug: '2_peter'),
  _BibleBook(id: 62, name: '1 John', chapters: 5, bibleHubSlug: '1_john'),
  _BibleBook(id: 63, name: '2 John', chapters: 1, bibleHubSlug: '2_john'),
  _BibleBook(id: 64, name: '3 John', chapters: 1, bibleHubSlug: '3_john'),
  _BibleBook(id: 65, name: 'Jude', chapters: 1, bibleHubSlug: 'jude'),
  _BibleBook(
    id: 66,
    name: 'Revelation',
    chapters: 22,
    bibleHubSlug: 'revelation',
  ),
];

final Map<String, _BibleBook> _booksByName = {
  for (final book in _canonicalBooks) book.name.toLowerCase(): book,
  'psalm': _canonicalBooks[18],
  'song of songs': _canonicalBooks[21],
};

final Map<int, _BibleBook> _booksById = {
  for (final book in _canonicalBooks) book.id: book,
};

final RegExp _chapterVerseRegex = RegExp(
  r'^((?:[1-3]\s+)?[A-Za-z]+(?:\s+[A-Za-z]+)*)\s+(\d+):(\d+)(?:\s*[–\-—]\s*\d+(?::\d+)?)?$',
);

final RegExp _singleNumberOrRangeRegex = RegExp(
  r'^((?:[1-3]\s+)?[A-Za-z]+(?:\s+[A-Za-z]+)*)\s+(\d+)(?:\s*[–\-—]\s*\d+)?$',
);

final RegExp _whitespaceRegex = RegExp(r'\s+');

/// A parsed starting Bible reference targeting a chapter and optional verse.
class BibleReference {
  final int bookId;
  final int chapter;
  final int? verse;

  const BibleReference({
    required this.bookId,
    required this.chapter,
    this.verse,
  });

  /// Lowercase underscore slug used by Bible Hub URLs (e.g. `1_john`, `psalms`).
  String get bibleHubSlug => _booksById[bookId]?.bibleHubSlug ?? '';

  /// Parses a human-readable Scripture reference into its starting chapter and
  /// optional starting verse. Returns `null` if [reference] cannot be parsed
  /// or is out of range for canonical book chapter counts.
  static BibleReference? tryParse(String reference) {
    final normalized = reference.trim().replaceAll(_whitespaceRegex, ' ');
    if (normalized.isEmpty) return null;

    final cvMatch = _chapterVerseRegex.firstMatch(normalized);
    if (cvMatch != null) {
      final bookName = cvMatch.group(1)!.toLowerCase();
      final book = _booksByName[bookName];
      if (book == null) return null;

      final chapter = int.tryParse(cvMatch.group(2)!);
      final verse = int.tryParse(cvMatch.group(3)!);
      if (chapter == null ||
          verse == null ||
          chapter < 1 ||
          chapter > book.chapters ||
          verse < 1) {
        return null;
      }

      return BibleReference(bookId: book.id, chapter: chapter, verse: verse);
    }

    final singleMatch = _singleNumberOrRangeRegex.firstMatch(normalized);
    if (singleMatch != null) {
      final bookName = singleMatch.group(1)!.toLowerCase();
      final book = _booksByName[bookName];
      if (book == null) return null;

      final firstNumber = int.tryParse(singleMatch.group(2)!);
      if (firstNumber == null || firstNumber < 1) return null;

      // For single-chapter books (Obadiah, Philemon, 2 John, 3 John, Jude),
      // shorthand references like "Jude 1-2" or "Philemon 4-7" denote verses.
      if (book.chapters == 1) {
        return BibleReference(bookId: book.id, chapter: 1, verse: firstNumber);
      }

      if (firstNumber > book.chapters) return null;
      return BibleReference(bookId: book.id, chapter: firstNumber);
    }

    return null;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BibleReference &&
          runtimeType == other.runtimeType &&
          bookId == other.bookId &&
          chapter == other.chapter &&
          verse == other.verse;

  @override
  int get hashCode => Object.hash(bookId, chapter, verse);

  @override
  String toString() {
    final name = _booksById[bookId]?.name ?? 'Book $bookId';
    return verse != null ? '$name $chapter:$verse' : '$name $chapter';
  }
}

/// Launches passages in the Berean Standard Bible (BSB) app via `bsb://` deep
/// links, falling back to the platform app store on mobile or Bible Hub on
/// desktop/web.
class BsbLauncher {
  static const String scheme = 'bsb';
  static const String host = 'bible';
  static const String androidPackageId = 'dev.ethnos.bsb';
  static const String iosAppStoreId = '6740620392';

  static Uri buildDeepLinkUri(BibleReference ref) {
    final path = ref.verse != null
        ? '${ref.bookId}/${ref.chapter}/${ref.verse}'
        : '${ref.bookId}/${ref.chapter}';
    return Uri.parse('$scheme://$host/$path');
  }

  static Uri buildWebFallbackUri(BibleReference ref) {
    return Uri.parse(
      'https://biblehub.com/bsb/${ref.bibleHubSlug}/${ref.chapter}.htm',
    );
  }

  static List<Uri> getFallbackUris(
    BibleReference ref, {
    TargetPlatform? platform,
    bool? isWeb,
  }) {
    final web = isWeb ?? kIsWeb;
    final currentPlatform = platform ?? defaultTargetPlatform;

    if (!web && currentPlatform == TargetPlatform.android) {
      return [
        Uri.parse('market://details?id=$androidPackageId'),
        Uri.parse(
          'https://play.google.com/store/apps/details?id=$androidPackageId',
        ),
      ];
    } else if (!web && currentPlatform == TargetPlatform.iOS) {
      return [Uri.parse('https://apps.apple.com/app/id$iosAppStoreId')];
    }

    return [buildWebFallbackUri(ref)];
  }

  static Future<bool> launchReference(
    BibleReference ref, {
    Future<bool> Function(Uri uri)? canLaunch,
    Future<bool> Function(Uri uri, {LaunchMode mode})? launch,
    TargetPlatform? platform,
    bool? isWeb,
  }) async {
    final canLaunchFn = canLaunch ?? canLaunchUrl;
    final launchFn =
        launch ??
        ((uri, {mode = LaunchMode.platformDefault}) =>
            launchUrl(uri, mode: mode));
    final web = isWeb ?? kIsWeb;
    final currentPlatform = platform ?? defaultTargetPlatform;

    if (!web) {
      final deepLinkUri = buildDeepLinkUri(ref);
      try {
        if (await canLaunchFn(deepLinkUri)) {
          if (await launchFn(
            deepLinkUri,
            mode: LaunchMode.externalApplication,
          )) {
            return true;
          }
        }
      } catch (_) {}

      // On Android 11+, package visibility checks can cause canLaunchUrl to
      // return false even when the target app is installed. Avoid calling
      // launchUrl directly on desktop/iOS to prevent OS "no app" dialogs.
      if (canLaunch == null &&
          launch == null &&
          currentPlatform == TargetPlatform.android) {
        try {
          if (await launchFn(
            deepLinkUri,
            mode: LaunchMode.externalApplication,
          )) {
            return true;
          }
        } catch (_) {}
      }
    }

    for (final uri in getFallbackUris(
      ref,
      platform: currentPlatform,
      isWeb: web,
    )) {
      try {
        if (await canLaunchFn(uri)) {
          if (await launchFn(uri, mode: LaunchMode.externalApplication)) {
            return true;
          }
        }
      } catch (_) {}
    }

    return false;
  }
}
