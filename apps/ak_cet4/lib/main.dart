import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

import 'adapters/assets/flutter_paper_asset_source.dart';
import 'adapters/audio/bili_audio_fetcher.dart';
import 'adapters/audio/media_kit_audio_engine.dart';
import 'adapters/export/platform_export.dart';
import 'adapters/storage/app_database.dart';
import 'adapters/storage/drift_app_storage_port.dart';
import 'app/ak_cet4_app.dart';
import 'app/ak_cet4_controller.dart';
import 'theme/ak_cet4_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  try {
    final AppDatabase database = await AppDatabase.openDefault();
    final DriftAppStoragePort storage = DriftAppStoragePort(database);
    final AkCetController controller = AkCetController(
      FlutterPaperAssetSource(),
      storage,
      BiliAudioFetcher(),
      MediaKitAudioEngine(),
      const PlatformExportPort(),
    );
    unawaited(controller.initialize());
    runApp(AkCetApp(controller: controller));
  } catch (error) {
    runApp(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AkCetTheme.light(),
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Failed to initialize local storage: $error\n'
                'Restart the app or use an in-memory session.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
