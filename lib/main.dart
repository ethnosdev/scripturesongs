import 'dart:async';

import 'package:just_audio_background/just_audio_background.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scripturesongs/app_state.dart';
import 'package:scripturesongs/services/download_manager.dart';
import 'package:scripturesongs/services/migration_service.dart';
import 'package:scripturesongs/services/service_locator.dart';
import 'package:scripturesongs/services/user_settings.dart';
import 'package:scripturesongs/ui/home/home_manager.dart';
import 'package:scripturesongs/ui/onboarding/onboarding_screen.dart';
import 'package:scripturesongs/ui/shell/adaptive_shell.dart';
import 'package:scripturesongs/ui/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.ethnosdev.scripturesongs.channel.audio',
      androidNotificationChannelName: 'Audio playback',
      androidNotificationOngoing: true,
    );
  } catch (e, st) {
    debugPrint('JustAudioBackground.init failed: $e\n$st');
  }

  setupLocator();

  bool hasSeenOnboarding = false;
  try {
    hasSeenOnboarding = await getIt<UserSettings>().getHasSeenOnboarding();
  } catch (e, st) {
    debugPrint('Failed to read onboarding setting: $e\n$st');
  }

  runApp(MyApp(showOnboarding: !hasSeenOnboarding));

  unawaited(_initializeServices());
}

Future<void> _initializeServices() async {
  // TODO: delete the migration service after a time.
  try {
    await getIt<MigrationService>().runMigration();
  } catch (e, st) {
    debugPrint('MigrationService failed: $e\n$st');
  }

  try {
    await getIt<DownloadManager>().init();
  } catch (e, st) {
    debugPrint('DownloadManager.init failed: $e\n$st');
  }

  try {
    await getIt<HomeManager>().init();
  } catch (e, st) {
    debugPrint('HomeManager.init failed: $e\n$st');
  }
}

class MyApp extends StatelessWidget {
  final bool showOnboarding;
  const MyApp({super.key, required this.showOnboarding});

  @override
  Widget build(BuildContext context) {
    final appState = getIt<AppState>();
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: appState.currentTheme,
      builder: (context, themeMode, child) {
        return MaterialApp(
          title: 'Scripture Songs',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: themeMode,
          home: showOnboarding
              ? const OnboardingScreen()
              : const AdaptiveShell(),
        );
      },
    );
  }
}
