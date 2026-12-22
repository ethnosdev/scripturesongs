import 'package:material_ui/material_ui.dart';
import 'package:scripturesongs/models/catalog_models.dart';

enum BookCoverMotif { arch, botanical, compass, columns, horizon, seal }

class BookCoverPalette {
  final Color primary;
  final Color secondary;
  final Color foil;
  final Color ink;
  final BookCoverMotif motif;

  const BookCoverPalette({
    required this.primary,
    required this.secondary,
    required this.foil,
    this.ink = const Color(0xFFFAF5EC),
    required this.motif,
  });

  /// Slightly darkened anchor for deep ambient gradients.
  Color get ambientBase {
    final hsl = HSLColor.fromColor(primary);
    return hsl
        .withLightness((hsl.lightness * 0.65).clamp(0.08, 0.32))
        .withSaturation((hsl.saturation * 0.85).clamp(0.15, 0.65))
        .toColor();
  }
}

class BookCoverTheme {
  static const String favoritesCollectionId = 'favorites';

  /// Curated editorial palette for the virtual Favorites collection.
  static const BookCoverPalette favoritesPalette = BookCoverPalette(
    primary: Color(0xFF8C4A32),
    secondary: Color(0xFF5A2C1D),
    foil: Color(0xFFE0B973),
    motif: BookCoverMotif.seal,
  );

  /// Curated palettes keyed by collection id.
  static const Map<String, BookCoverPalette> curated = {
    'philippians': BookCoverPalette(
      primary: Color(0xFF7D3238),
      secondary: Color(0xFF4B1B20),
      foil: Color(0xFFC9A461),
      motif: BookCoverMotif.arch,
    ),
    '1john': BookCoverPalette(
      primary: Color(0xFF243B55),
      secondary: Color(0xFF142233),
      foil: Color(0xFFD4A359),
      motif: BookCoverMotif.compass,
    ),
    'jude': BookCoverPalette(
      primary: Color(0xFF2F4A3C),
      secondary: Color(0xFF1A2B22),
      foil: Color(0xFFC49B66),
      motif: BookCoverMotif.botanical,
    ),
    favoritesCollectionId: favoritesPalette,
  };

  /// 12 warm editorial palettes used deterministically when a collection
  /// omits explicit style metadata (scales cleanly across all 66 Bible books).
  static const List<BookCoverPalette> fallbackRing = [
    BookCoverPalette(
      primary: Color(0xFF7D3238), // Warm Burgundy
      secondary: Color(0xFF4B1B20),
      foil: Color(0xFFC9A461),
      motif: BookCoverMotif.arch,
    ),
    BookCoverPalette(
      primary: Color(0xFF243B55), // Midnight Indigo
      secondary: Color(0xFF142233),
      foil: Color(0xFFD4A359),
      motif: BookCoverMotif.compass,
    ),
    BookCoverPalette(
      primary: Color(0xFF2F4A3C), // Forest Olive
      secondary: Color(0xFF1A2B22),
      foil: Color(0xFFC49B66),
      motif: BookCoverMotif.botanical,
    ),
    BookCoverPalette(
      primary: Color(0xFF6B4423), // Umber Leather
      secondary: Color(0xFF3E2613),
      foil: Color(0xFFD8B77D),
      motif: BookCoverMotif.columns,
    ),
    BookCoverPalette(
      primary: Color(0xFF3B4D5C), // Slate Harbor
      secondary: Color(0xFF222E38),
      foil: Color(0xFFD3B483),
      motif: BookCoverMotif.horizon,
    ),
    BookCoverPalette(
      primary: Color(0xFF5A3748), // Plum Velvet
      secondary: Color(0xFF351E2A),
      foil: Color(0xFFD7B079),
      motif: BookCoverMotif.seal,
    ),
    BookCoverPalette(
      primary: Color(0xFF8C4A32), // Terracotta
      secondary: Color(0xFF572B1C),
      foil: Color(0xFFE0B973),
      motif: BookCoverMotif.arch,
    ),
    BookCoverPalette(
      primary: Color(0xFF2D5054), // Deep Teal
      secondary: Color(0xFF182F32),
      foil: Color(0xFFCCAC74),
      motif: BookCoverMotif.horizon,
    ),
    BookCoverPalette(
      primary: Color(0xFF5B5536), // Antique Moss
      secondary: Color(0xFF35311E),
      foil: Color(0xFFD9BC7E),
      motif: BookCoverMotif.botanical,
    ),
    BookCoverPalette(
      primary: Color(0xFF4A3D58), // Evening Amethyst
      secondary: Color(0xFF2A2233),
      foil: Color(0xFFD5B582),
      motif: BookCoverMotif.compass,
    ),
    BookCoverPalette(
      primary: Color(0xFF7A3E2E), // Burnished Rust
      secondary: Color(0xFF492218),
      foil: Color(0xFFDDB677),
      motif: BookCoverMotif.columns,
    ),
    BookCoverPalette(
      primary: Color(0xFF3A4640), // Charcoal Pine
      secondary: Color(0xFF212824),
      foil: Color(0xFFC9A970),
      motif: BookCoverMotif.seal,
    ),
  ];

  /// Resolves a cohesive palette for a [collection] using curated entries,
  /// optional `collection.accentHex` / `collection.motif` overrides, or a
  /// deterministic hash into [fallbackRing].
  static BookCoverPalette forCollection(Collection collection) {
    return forCollectionId(
      collection.id,
      accentHex: collection.accentHex,
      motifName: collection.motif,
    );
  }

  static BookCoverPalette forCollectionId(
    String collectionId, {
    String? accentHex,
    String? motifName,
  }) {
    final base = curated[collectionId] ?? _fallbackForId(collectionId);
    final parsedAccent = _parseHex(accentHex);
    final parsedMotif = _parseMotif(motifName);

    if (parsedAccent == null && parsedMotif == null) {
      return base;
    }

    final primary = parsedAccent ?? base.primary;
    final hsl = HSLColor.fromColor(primary);
    final secondary = hsl
        .withLightness((hsl.lightness * 0.58).clamp(0.08, 0.4))
        .toColor();

    return BookCoverPalette(
      primary: primary,
      secondary: secondary,
      foil: base.foil,
      ink: base.ink,
      motif: parsedMotif ?? base.motif,
    );
  }

  static BookCoverPalette _fallbackForId(String id) {
    final hash = _stableHash(id);
    final palette = fallbackRing[hash % fallbackRing.length];
    final motif = BookCoverMotif.values[(hash ~/ 7) % BookCoverMotif.values.length];
    return BookCoverPalette(
      primary: palette.primary,
      secondary: palette.secondary,
      foil: palette.foil,
      ink: palette.ink,
      motif: motif,
    );
  }

  /// Deterministic FNV-1a 32-bit hash so colors stay identical across runs/platforms.
  static int _stableHash(String input) {
    int hash = 0x811c9dc5;
    for (int i = 0; i < input.length; i++) {
      hash ^= input.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  static Color? _parseHex(String? hex) {
    if (hex == null || hex.isEmpty) return null;
    var cleaned = hex.trim().replaceFirst('#', '');
    if (cleaned.length == 6) {
      cleaned = 'FF$cleaned';
    }
    if (cleaned.length != 8) return null;
    final value = int.tryParse(cleaned, radix: 16);
    if (value == null) return null;
    return Color(value);
  }

  static BookCoverMotif? _parseMotif(String? name) {
    if (name == null || name.isEmpty) return null;
    final lower = name.trim().toLowerCase();
    for (final motif in BookCoverMotif.values) {
      if (motif.name == lower) return motif;
    }
    return null;
  }
}
