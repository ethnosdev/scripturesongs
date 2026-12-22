import 'package:material_ui/material_ui.dart';
import 'package:scripturesongs/services/service_locator.dart';
import 'package:scripturesongs/services/user_settings.dart';
import 'package:scripturesongs/ui/shell/adaptive_shell.dart';
import 'package:scripturesongs/ui/theme/app_theme.dart';

class OnboardingData {
  final String text;
  final IconData icon;

  const OnboardingData({required this.text, required this.icon});
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const List<OnboardingData> _pages = [
    OnboardingData(
      text: "This is a project to put the words of the entire Bible to music.",
      icon: Icons.music_note_rounded,
    ),
    OnboardingData(
      text:
          "We believe that God's word should be available without cost and without restriction.",
      icon: Icons.volunteer_activism_rounded,
    ),
    OnboardingData(
      text:
          "All of the songs in this app are free to listen to, free to download, free to share, and free to modify.",
      icon: Icons.share_rounded,
    ),
    OnboardingData(
      text:
          "The lyrics are the plain text of the Berean Standard Bible, a modern English translation from Hebrew and Greek that was released to the public domain in 2023.",
      icon: Icons.menu_book_rounded,
    ),
    OnboardingData(
      text:
          "The music and voices were generated with Suno and ElevenLabs. Our goal is to create a select list of high quality songs that make it enjoyable to listen to scripture. We are not interested in mass producing AI slop.",
      icon: Icons.auto_awesome_rounded,
    ),
    OnboardingData(
      text:
          "If you would like to join this project and put one book or chapter of the Bible to music, please contact us.",
      icon: Icons.group_add_rounded,
    ),
  ];

  Future<void> _finishOnboarding() async {
    final userSettings = getIt<UserSettings>();
    await userSettings.setHasSeenOnboarding(true);

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const AdaptiveShell()),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = EditorialColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.35),
            radius: 1.15,
            colors: [
              Color.lerp(
                colors.background,
                colors.brandAccent,
                isDark ? 0.18 : 0.07,
              )!,
              colors.background,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 16, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'SCRIPTURE SONGS',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  letterSpacing: 1.6,
                                  color: colors.inkTertiary,
                                ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: _finishOnboarding,
                          style: TextButton.styleFrom(
                            foregroundColor: colors.inkSecondary,
                          ),
                          child: const Text('Skip'),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: _pages.length,
                      onPageChanged: (index) {
                        setState(() => _currentPage = index);
                      },
                      itemBuilder: (context, index) {
                        final page = _pages[index];
                        return Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 32,
                              vertical: 16,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 96,
                                  height: 96,
                                  decoration: BoxDecoration(
                                    color: colors.surfaceElevated,
                                    borderRadius: BorderRadius.circular(28),
                                    border: Border.all(
                                      color: colors.brandAccent.withValues(
                                        alpha: 0.28,
                                      ),
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: isDark ? 0.3 : 0.08,
                                        ),
                                        blurRadius: 24,
                                        offset: const Offset(0, 10),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    page.icon,
                                    size: 42,
                                    color: colors.brandAccent,
                                  ),
                                ),
                                const SizedBox(height: 36),
                                Text(
                                  page.text,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(
                                        fontFamily: AppTheme.displayFont,
                                        height: 1.42,
                                        letterSpacing: -0.2,
                                        color: colors.inkPrimary,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 28,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(
                              _pages.length,
                              (index) => AnimatedContainer(
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeOutCubic,
                                margin: const EdgeInsets.only(right: 6),
                                height: 7,
                                width: _currentPage == index ? 22 : 7,
                                decoration: BoxDecoration(
                                  color: _currentPage == index
                                      ? colors.brandAccent
                                      : colors.borderSubtle,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        FilledButton(
                          onPressed: () {
                            if (_currentPage == _pages.length - 1) {
                              _finishOnboarding();
                            } else {
                              _pageController.nextPage(
                                duration: const Duration(milliseconds: 320),
                                curve: Curves.easeOutCubic,
                              );
                            }
                          },
                          child: Text(
                            _currentPage == _pages.length - 1
                                ? 'Get Started'
                                : 'Next',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
