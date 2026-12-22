import 'package:material_ui/material_ui.dart';
import 'package:scripturesongs/ui/theme/book_cover_theme.dart';

/// Smoothly cross-fading ambient editorial backdrop tinted by the playing
/// collection's palette while preserving crisp WCAG contrast for lyrics.
class AmbientBackdrop extends StatelessWidget {
  final BookCoverPalette palette;
  final Widget child;
  final bool immersive;

  const AmbientBackdrop({
    super.key,
    required this.palette,
    required this.child,
    this.immersive = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // On Now Playing / Theater mode we always lean into a rich, reverent
    // tinted canvas that lets white/cream lyrics glow calmly in both themes.
    final topColor = immersive
        ? Color.lerp(palette.primary, const Color(0xFF14110E), 0.34)!
        : (isDark
              ? Color.lerp(palette.ambientBase, const Color(0xFF12100E), 0.52)!
              : Color.lerp(palette.primary, const Color(0xFFFAF7F2), 0.86)!);

    final bottomColor = immersive
        ? Color.lerp(palette.secondary, const Color(0xFF0E0C0A), 0.62)!
        : (isDark ? const Color(0xFF12100E) : const Color(0xFFFAF7F2));

    final glowColor = immersive
        ? palette.foil.withValues(alpha: 0.14)
        : palette.primary.withValues(alpha: isDark ? 0.18 : 0.08);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [topColor, bottomColor],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.45),
                  radius: 1.05,
                  colors: [glowColor, Colors.transparent],
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}
