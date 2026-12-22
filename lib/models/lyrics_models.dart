class LyricLine {
  final int startMs;
  final int? endMs;
  final String text;
  final bool isInstrumental;

  const LyricLine({
    required this.startMs,
    this.endMs,
    required this.text,
    this.isInstrumental = false,
  });

  factory LyricLine.fromJson(Map<String, dynamic> json) {
    return LyricLine(
      startMs: (json['startMs'] as num).toInt(),
      endMs: json['endMs'] != null ? (json['endMs'] as num).toInt() : null,
      text: (json['text'] as String?) ?? '',
      isInstrumental: (json['isInstrumental'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    'startMs': startMs,
    if (endMs != null) 'endMs': endMs,
    'text': text,
    if (isInstrumental) 'isInstrumental': true,
  };
}

class SyncedLyrics {
  final String versionId;
  final String trackId;
  final String reference;
  final List<LyricLine> lines;

  const SyncedLyrics({
    required this.versionId,
    required this.trackId,
    required this.reference,
    required this.lines,
  });

  factory SyncedLyrics.fromJson(Map<String, dynamic> json) {
    final rawLines = (json['lines'] as List? ?? const [])
        .map((e) => LyricLine.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    rawLines.sort((a, b) => a.startMs.compareTo(b.startMs));

    return SyncedLyrics(
      versionId: (json['versionId'] as String?) ?? '',
      trackId: (json['trackId'] as String?) ?? '',
      reference: (json['reference'] as String?) ?? '',
      lines: List.unmodifiable(rawLines),
    );
  }

  Map<String, dynamic> toJson() => {
    'versionId': versionId,
    'trackId': trackId,
    'reference': reference,
    'lines': lines.map((l) => l.toJson()).toList(),
  };

  /// Returns the greatest index where `lines[i].startMs <= position.inMilliseconds`,
  /// or `-1` if [position] is before the first line or [lines] is empty.
  ///
  /// Uses binary search (O(log n)) assuming [lines] are sorted ascending by `startMs`.
  int activeIndexAt(Duration position) {
    if (lines.isEmpty) return -1;
    final ms = position.inMilliseconds;
    if (ms < lines.first.startMs) return -1;

    int low = 0;
    int high = lines.length - 1;
    int result = -1;

    while (low <= high) {
      final mid = low + ((high - low) >> 1);
      if (lines[mid].startMs <= ms) {
        result = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return result;
  }
}
