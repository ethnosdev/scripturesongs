import 'package:get_it/get_it.dart';
import 'package:scripturesongs/app_state.dart';
import 'package:scripturesongs/services/api_service.dart';
import 'package:scripturesongs/services/audio_manager.dart';
import 'package:scripturesongs/services/download_manager.dart';
import 'package:scripturesongs/services/lyrics_service.dart';
import 'package:scripturesongs/services/migration_service.dart';
import 'package:scripturesongs/services/storage_service.dart';
import 'package:scripturesongs/services/user_settings.dart';
import 'package:scripturesongs/services/wakelock_service.dart';
import 'package:scripturesongs/ui/home/home_manager.dart';

final GetIt getIt = GetIt.instance;

void setupLocator() {
  getIt.registerLazySingleton<ApiService>(() => ApiService());
  getIt.registerLazySingleton<StorageService>(() => StorageService());
  getIt.registerLazySingleton<UserSettings>(() => UserSettings());
  getIt.registerLazySingleton<DownloadManager>(() => DownloadManager());
  getIt.registerLazySingleton<LyricsService>(() => LyricsService());
  getIt.registerLazySingleton<AppState>(() => AppState(getIt<UserSettings>()));
  getIt.registerLazySingleton<AudioManager>(() => AudioManager());
  getIt.registerLazySingleton<HomeManager>(() => HomeManager());
  getIt.registerLazySingleton<MigrationService>(() => MigrationService());
  getIt.registerLazySingleton<WakelockService>(() => WakelockService());
}
