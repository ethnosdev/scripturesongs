import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:scripturesongs/app_state.dart';
import 'package:scripturesongs/services/service_locator.dart';
import 'package:scripturesongs/ui/about/about_screen.dart';
import 'package:scripturesongs/ui/theme/app_theme.dart';

class SettingsScreen extends StatelessWidget {
  final bool embedded;
  final VoidCallback? onOpenAbout;

  const SettingsScreen({super.key, this.embedded = false, this.onOpenAbout});

  @override
  Widget build(BuildContext context) {
    final appState = getIt<AppState>();
    final colors = EditorialColors.of(context);

    final content = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            embedded ? 28 : 16,
            embedded ? 28 : 12,
            embedded ? 28 : 16,
            36,
          ),
          children: [
            if (embedded) ...[
              Text(
                'PREFERENCES',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  letterSpacing: 1.4,
                  color: colors.inkTertiary,
                ),
              ),
              const SizedBox(height: 6),
              Text('Settings', style: Theme.of(context).textTheme.displayMedium),
              const SizedBox(height: 24),
            ],
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 10),
              child: Text(
                'APPEARANCE',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  letterSpacing: 1.3,
                  color: colors.inkTertiary,
                ),
              ),
            ),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Theme',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Choose warm parchment light, charcoal dark, or match your device.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ValueListenableBuilder<ThemeMode>(
                      valueListenable: appState.currentTheme,
                      builder: (context, themeMode, _) {
                        return SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<ThemeMode>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.light,
                                icon: Icon(Icons.light_mode_outlined, size: 18),
                                label: Text('Light'),
                              ),
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.system,
                                icon: Icon(Icons.smartphone_outlined, size: 18),
                                label: Text('System'),
                              ),
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.dark,
                                icon: Icon(Icons.dark_mode_outlined, size: 18),
                                label: Text('Dark'),
                              ),
                            ],
                            selected: {themeMode},
                            onSelectionChanged: (Set<ThemeMode> selection) {
                              appState.updateTheme(selection.first);
                            },
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 26),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 10),
              child: Text(
                'ABOUT',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  letterSpacing: 1.3,
                  color: colors.inkTertiary,
                ),
              ),
            ),
            Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 4,
                    ),
                    leading: Icon(
                      Icons.info_outline_rounded,
                      color: colors.brandAccent,
                    ),
                    title: const Text('About Scripture Songs'),
                    subtitle: Text(
                      'Mission, Berean Standard Bible & contact',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      color: colors.inkTertiary,
                    ),
                    onTap: () {
                      if (onOpenAbout != null) {
                        onOpenAbout!();
                      } else {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AboutScreen(),
                          ),
                        );
                      }
                    },
                  ),
                  const Divider(indent: 18, endIndent: 18),
                  FutureBuilder<PackageInfo>(
                    future: PackageInfo.fromPlatform(),
                    builder: (context, snapshot) {
                      final version = snapshot.data?.version ?? '…';
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                        ),
                        leading: Icon(
                          Icons.tag_rounded,
                          color: colors.inkTertiary,
                        ),
                        title: const Text('Version'),
                        trailing: Text(
                          version,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (embedded) return content;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: content,
    );
  }
}
