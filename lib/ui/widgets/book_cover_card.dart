import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:scripturesongs/ui/theme/app_theme.dart';
import 'package:scripturesongs/ui/theme/book_cover_theme.dart';

enum BookCoverSize { micro, card, hero }

class BookCoverCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final BookCoverPalette palette;
  final BookCoverSize size;
  final double? width;
  final double? height;
  final String? eyebrow;

  const BookCoverCard({
    super.key,
    required this.title,
    this.subtitle,
    required this.palette,
    this.size = BookCoverSize.card,
    this.width,
    this.height,
    this.eyebrow,
  });

  @override
  Widget build(BuildContext context) {
    final isMicro = size == BookCoverSize.micro;
    final isHero = size == BookCoverSize.hero;

    final borderRadius = switch (size) {
      BookCoverSize.micro => 10.0,
      BookCoverSize.card => 14.0,
      BookCoverSize.hero => 18.0,
    };

    final content = Container(
      width: width ?? (isMicro ? 44 : null),
      height: height ?? (isMicro ? 44 : null),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.primary, palette.secondary],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isHero ? 0.34 : 0.2),
            blurRadius: isHero ? 28 : (isMicro ? 6 : 16),
            offset: Offset(0, isHero ? 14 : (isMicro ? 2 : 8)),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Soft warm radial sheen
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.35, -0.55),
                  radius: 1.15,
                  colors: [
                    palette.foil.withValues(alpha: 0.16),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            // Spine, hairline frame, and geometric motif
            CustomPaint(
              painter: _BookCoverPainter(
                foil: palette.foil,
                motif: palette.motif,
                sizeMode: size,
              ),
            ),
            // Typography
            if (isMicro)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(left: 3),
                  child: Text(
                    _monogram(title),
                    style: TextStyle(
                      fontFamily: AppTheme.displayFont,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
              )
            else
              Padding(
                padding: EdgeInsets.fromLTRB(
                  isHero ? 24 : 18,
                  isHero ? 22 : 16,
                  isHero ? 20 : 14,
                  isHero ? 22 : 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (eyebrow != null && eyebrow!.isNotEmpty)
                      Text(
                        eyebrow!.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontFamily: AppTheme.bodyFont,
                          fontSize: isHero ? 10.5 : 9,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.6,
                          color: palette.foil.withValues(alpha: 0.9),
                        ),
                      )
                    else
                      Container(
                        width: isHero ? 24 : 18,
                        height: 1,
                        margin: const EdgeInsets.only(top: 6),
                        color: palette.foil.withValues(alpha: 0.6),
                      ),
                    const Spacer(),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isHero ? 180 : 140,
                        ),
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            fontFamily: AppTheme.displayFont,
                            fontSize: isHero ? 30 : 23,
                            fontWeight: FontWeight.w500,
                            height: 1.08,
                            letterSpacing: -0.4,
                            color: palette.ink,
                          ),
                        ),
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      SizedBox(height: isHero ? 8 : 6),
                      Text(
                        subtitle!.toUpperCase(),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontFamily: AppTheme.bodyFont,
                          fontSize: isHero ? 10 : 8.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.3,
                          height: 1.3,
                          color: palette.ink.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                    const Spacer(),
                    Container(
                      width: isHero ? 28 : 20,
                      height: 1,
                      color: palette.foil.withValues(alpha: 0.55),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );

    if (width != null || height != null || isMicro) {
      return content;
    }

    return AspectRatio(aspectRatio: 4 / 5, child: content);
  }

  static String _monogram(String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return 'S';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[0].length <= 2) {
      return '${parts[0]}${parts[1][0]}'.toUpperCase();
    }
    return trimmed[0].toUpperCase();
  }
}

class _BookCoverPainter extends CustomPainter {
  final Color foil;
  final BookCoverMotif motif;
  final BookCoverSize sizeMode;

  const _BookCoverPainter({
    required this.foil,
    required this.motif,
    required this.sizeMode,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final isMicro = sizeMode == BookCoverSize.micro;

    // Left book-spine crease
    final spineX = isMicro ? 5.5 : size.width * 0.068;
    final spineShadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.24)
      ..strokeWidth = 1.0;
    final spineHighlight = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 0.8;
    canvas.drawLine(Offset(spineX, 0), Offset(spineX, size.height), spineShadow);
    canvas.drawLine(
      Offset(spineX + 1.2, 0),
      Offset(spineX + 1.2, size.height),
      spineHighlight,
    );

    if (isMicro) {
      final dotPaint = Paint()..color = foil.withValues(alpha: 0.45);
      canvas.drawCircle(
        Offset(size.width / 2 + 2, size.height - 7),
        1.5,
        dotPaint,
      );
      return;
    }

    // Subtle inset double-hairline frame
    final inset = sizeMode == BookCoverSize.hero ? 12.0 : 9.0;
    final leftInset = spineX + (sizeMode == BookCoverSize.hero ? 9.0 : 7.0);
    final outerRect = Rect.fromLTRB(
      leftInset,
      inset,
      size.width - inset,
      size.height - inset,
    );
    final framePaint = Paint()
      ..color = foil.withValues(alpha: 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    canvas.drawRRect(
      RRect.fromRectAndRadius(outerRect, const Radius.circular(4)),
      framePaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(outerRect.deflate(3.5), const Radius.circular(2.5)),
      framePaint..color = foil.withValues(alpha: 0.13),
    );

    // Subtle geometric motif watermark
    final motifPaint = Paint()
      ..color = foil.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = sizeMode == BookCoverSize.hero ? 1.2 : 1.0;

    final cx = outerRect.center.dx;
    final cy = outerRect.center.dy;
    final r = math.min(outerRect.width, outerRect.height) * 0.36;

    switch (motif) {
      case BookCoverMotif.arch:
        final archPath = Path()
          ..moveTo(cx - r * 0.85, cy + r * 1.15)
          ..lineTo(cx - r * 0.85, cy - r * 0.15)
          ..arcToPoint(
            Offset(cx + r * 0.85, cy - r * 0.15),
            radius: Radius.circular(r * 0.85),
          )
          ..lineTo(cx + r * 0.85, cy + r * 1.15);
        canvas.drawPath(archPath, motifPaint);
        final innerArch = Path()
          ..moveTo(cx - r * 0.62, cy + r * 1.15)
          ..lineTo(cx - r * 0.62, cy - r * 0.15)
          ..arcToPoint(
            Offset(cx + r * 0.62, cy - r * 0.15),
            radius: Radius.circular(r * 0.62),
          )
          ..lineTo(cx + r * 0.62, cy + r * 1.15);
        canvas.drawPath(innerArch, motifPaint);
      case BookCoverMotif.compass:
        canvas.drawCircle(Offset(cx, cy), r, motifPaint);
        canvas.drawCircle(Offset(cx, cy), r * 0.68, motifPaint);
        for (int i = 0; i < 8; i++) {
          final angle = i * math.pi / 4;
          final innerR = i.isEven ? r * 0.15 : r * 0.55;
          canvas.drawLine(
            Offset(cx + math.cos(angle) * innerR, cy + math.sin(angle) * innerR),
            Offset(cx + math.cos(angle) * r * 1.1, cy + math.sin(angle) * r * 1.1),
            motifPaint,
          );
        }
      case BookCoverMotif.botanical:
        canvas.drawLine(
          Offset(cx, cy + r * 1.15),
          Offset(cx, cy - r * 1.05),
          motifPaint,
        );
        for (int i = -1; i <= 1; i++) {
          final y = cy + i * r * 0.42;
          final leftLeaf = Path()
            ..moveTo(cx, y)
            ..quadraticBezierTo(cx - r * 0.6, y - r * 0.08, cx - r * 0.72, y - r * 0.42)
            ..quadraticBezierTo(cx - r * 0.25, y - r * 0.38, cx, y);
          final rightLeaf = Path()
            ..moveTo(cx, y)
            ..quadraticBezierTo(cx + r * 0.6, y - r * 0.08, cx + r * 0.72, y - r * 0.42)
            ..quadraticBezierTo(cx + r * 0.25, y - r * 0.38, cx, y);
          canvas.drawPath(leftLeaf, motifPaint);
          canvas.drawPath(rightLeaf, motifPaint);
        }
      case BookCoverMotif.columns:
        for (final dx in [-0.7, -0.24, 0.24, 0.7]) {
          final x = cx + dx * r;
          canvas.drawLine(
            Offset(x, cy - r * 0.9),
            Offset(x, cy + r * 0.9),
            motifPaint,
          );
        }
        canvas.drawLine(
          Offset(cx - r * 0.9, cy - r * 0.9),
          Offset(cx + r * 0.9, cy - r * 0.9),
          motifPaint,
        );
        canvas.drawLine(
          Offset(cx - r * 0.9, cy + r * 0.9),
          Offset(cx + r * 0.9, cy + r * 0.9),
          motifPaint,
        );
      case BookCoverMotif.horizon:
        canvas.drawArc(
          Rect.fromCircle(center: Offset(cx, cy + r * 0.25), radius: r * 0.75),
          math.pi,
          math.pi,
          false,
          motifPaint,
        );
        for (int i = 0; i < 4; i++) {
          final y = cy + r * 0.25 + i * r * 0.24;
          final halfW = r * (0.95 - i * 0.14);
          canvas.drawLine(Offset(cx - halfW, y), Offset(cx + halfW, y), motifPaint);
        }
      case BookCoverMotif.seal:
        canvas.drawCircle(Offset(cx, cy), r * 0.92, motifPaint);
        final diamond = Path()
          ..moveTo(cx, cy - r * 0.72)
          ..lineTo(cx + r * 0.72, cy)
          ..lineTo(cx, cy + r * 0.72)
          ..lineTo(cx - r * 0.72, cy)
          ..close();
        canvas.drawPath(diamond, motifPaint);
        canvas.drawCircle(Offset(cx, cy), r * 0.25, motifPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _BookCoverPainter oldDelegate) {
    return oldDelegate.foil != foil ||
        oldDelegate.motif != motif ||
        oldDelegate.sizeMode != sizeMode;
  }
}
