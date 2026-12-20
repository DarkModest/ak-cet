import 'dart:io';

import 'package:ak_cet4/adapters/audio/media_kit_audio_engine.dart';
import 'package:ak_cet4/adapters/export/platform_export.dart';
import 'package:cet_core/cet_core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';

/// Channel used by `file_selector`'s default method-channel implementation.
///
/// Mocking it keeps the adapter on its real `getSaveLocation` code path while
/// avoiding any desktop/mobile plugin registration in the test process.
const MethodChannel _fileSelectorChannel = MethodChannel(
  'plugins.flutter.io/file_selector',
);

const PlatformExportPort _port = PlatformExportPort();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final TestDefaultBinaryMessenger messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  group('PlatformExportPort.exportMarkdown', () {
    test('writes exact UTF-8 content and returns ExportSaved', () async {
      final Directory tempDir = await _createTempDir();
      addTearDown(() async {
        await tempDir.delete(recursive: true);
      });
      final _FileSelectorDialogFake dialog = _FileSelectorDialogFake(messenger);
      addTearDown(dialog.reset);

      const String fileName = 'report.md';
      const String content =
          '# 报告\n\nListening: “hello” — 中文 🚀\n\n- item one\n';
      final String destination = _pathIn(tempDir, fileName);
      dialog.selectedPath = destination;

      final ExportOutcome outcome = await _port.exportMarkdown(
        suggestedFileName: fileName,
        content: content,
      );

      expect(outcome, isA<ExportSaved>());
      final ExportSaved saved = outcome as ExportSaved;
      expect(saved.location, destination);
      final File file = File(destination);
      expect(await file.exists(), isTrue);
      expect(await file.readAsString(), content);
      expect(dialog.calls, hasLength(1));
      expect(dialog.calls.single.method, 'getSavePath');
      expect(
        dialog.calls.single.arguments,
        containsPair('suggestedName', fileName),
      );
    });

    test('returns ExportCancelled without writing when the dialog is cancelled',
        () async {
      final Directory tempDir = await _createTempDir();
      addTearDown(() async {
        await tempDir.delete(recursive: true);
      });
      final _FileSelectorDialogFake dialog = _FileSelectorDialogFake(messenger);
      addTearDown(dialog.reset);

      dialog.selectedPath = null;

      final ExportOutcome outcome = await _port.exportMarkdown(
        suggestedFileName: 'report.md',
        content: '# should never reach disk\n',
      );

      expect(outcome, isA<ExportCancelled>());
      expect(dialog.calls, hasLength(1));
      expect(dialog.calls.single.method, 'getSavePath');
      expect(tempDir.listSync(), isEmpty);
    });
  });

  group('PlatformExportPort.exportJson', () {
    test('writes exact UTF-8 content and returns ExportSaved', () async {
      final Directory tempDir = await _createTempDir();
      addTearDown(() async {
        await tempDir.delete(recursive: true);
      });
      final _FileSelectorDialogFake dialog = _FileSelectorDialogFake(messenger);
      addTearDown(dialog.reset);

      const String fileName = 'results.json';
      const String content =
          '{"paper_id": "2024_06_1", "score": 710, "note": "满分 🚀"}\n';
      final String destination = _pathIn(tempDir, fileName);
      dialog.selectedPath = destination;

      final ExportOutcome outcome = await _port.exportJson(
        suggestedFileName: fileName,
        content: content,
      );

      expect(outcome, isA<ExportSaved>());
      final ExportSaved saved = outcome as ExportSaved;
      expect(saved.location, destination);
      final File file = File(destination);
      expect(await file.exists(), isTrue);
      expect(await file.readAsString(), content);
      expect(dialog.calls, hasLength(1));
      expect(dialog.calls.single.method, 'getSavePath');
      expect(
        dialog.calls.single.arguments,
        containsPair('suggestedName', fileName),
      );
    });

    test('returns ExportCancelled without writing when the dialog is cancelled',
        () async {
      final Directory tempDir = await _createTempDir();
      addTearDown(() async {
        await tempDir.delete(recursive: true);
      });
      final _FileSelectorDialogFake dialog = _FileSelectorDialogFake(messenger);
      addTearDown(dialog.reset);

      dialog.selectedPath = null;

      final ExportOutcome outcome = await _port.exportJson(
        suggestedFileName: 'results.json',
        content: '{"score": 0}\n',
      );

      expect(outcome, isA<ExportCancelled>());
      expect(dialog.calls, hasLength(1));
      expect(dialog.calls.single.method, 'getSavePath');
      expect(tempDir.listSync(), isEmpty);
    });
  });

  group('PlatformExportPort.copyToClipboard', () {
    test('sends the exact markdown text through Clipboard.setData', () async {
      final List<MethodCall> calls = _mockPlatformChannel(messenger);
      addTearDown(() {
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      });

      const String text = '# 报告\n\n- 第一项\n- second item\n';
      await _port.copyToClipboard(text);

      expect(calls, hasLength(1));
      final MethodCall call = calls.single;
      expect(call.method, 'Clipboard.setData');
      expect(call.arguments, <String, Object?>{'text': text});
    });

    test('sends the exact prompt text through Clipboard.setData', () async {
      final List<MethodCall> calls = _mockPlatformChannel(messenger);
      addTearDown(() {
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      });

      const String prompt =
          '请根据以下作文题目写一段英文回答：The quick brown fox jumps.';
      await _port.copyToClipboard(prompt);

      expect(calls, hasLength(1));
      final MethodCall call = calls.single;
      expect(call.method, 'Clipboard.setData');
      expect(call.arguments, <String, Object?>{'text': prompt});
    });
  });

  group('MediaKitAudioEngine', () {
    test('starts idle with zero duration and disposes safely without a player',
        () async {
      final MediaKitAudioEngine engine =
          MediaKitAudioEngine(enableSystemIntegration: false);
      addTearDown(engine.dispose);

      final AudioPlaybackState state = engine.currentState;
      expect(state.status, AudioPlaybackStatus.idle);
      expect(state.position, const Millis(0));
      expect(state.duration, const Millis(0));
      expect(state.speed, 1.0);
      expect(state.sourcePath, isNull);
      expect(state.errorMessage, isNull);

      await engine.dispose();
      expect(engine.currentState.status, AudioPlaybackStatus.idle);
    });

    test('seek is a no-op when no source is loaded', () async {
      final MediaKitAudioEngine engine =
          MediaKitAudioEngine(enableSystemIntegration: false);
      addTearDown(engine.dispose);

      await engine.seek(const Millis(5000));
      expect(engine.currentState.status, AudioPlaybackStatus.idle);
      expect(engine.currentState.position, const Millis(0));
    });
  });

  group('PlatformExportPort share fallback and atomicity', () {
    test('sanitizes traversal file names and cleans up on dismiss', () async {
      final Directory tempDir = await _createTempDir();
      addTearDown(() async {
        await tempDir.delete(recursive: true);
      });
      String? sharedPath;
      final PlatformExportPort sharePort = PlatformExportPort(
        saveLocationProvider: ({
          List<XTypeGroup> acceptedTypeGroups = const <XTypeGroup>[],
          String? suggestedName,
        }) async {
          throw UnimplementedError('no save dialog');
        },
        tempDirectoryProvider: () async => tempDir,
        shareProvider: (ShareParams params) async {
          sharedPath = params.files!.single.path;
          return const ShareResult('cancelled', ShareResultStatus.dismissed);
        },
      );

      final ExportOutcome outcome = await sharePort.exportMarkdown(
        suggestedFileName: r'..\..\CON.md',
        content: '# secret\n',
      );

      expect(outcome, isA<ExportCancelled>());
      expect(sharedPath, isNotNull);
      expect(sharedPath, contains(tempDir.path));
      expect(await File(sharedPath!).exists(), isFalse);
      expect(tempDir.listSync(), isEmpty);
    });

    test('atomically overwrites existing export file without leftovers',
        () async {
      final Directory tempDir = await _createTempDir();
      addTearDown(() async {
        await tempDir.delete(recursive: true);
      });
      final String destination = _pathIn(tempDir, 'report.md');
      await File(destination).writeAsString('old content');
      final PlatformExportPort overwritePort = PlatformExportPort(
        saveLocationProvider: ({
          List<XTypeGroup> acceptedTypeGroups = const <XTypeGroup>[],
          String? suggestedName,
        }) async =>
            FileSaveLocation(destination),
      );

      final ExportOutcome outcome = await overwritePort.exportMarkdown(
        suggestedFileName: 'report.md',
        content: 'new content',
      );

      expect(outcome, isA<ExportSaved>());
      expect(await File(destination).readAsString(), 'new content');
      expect(tempDir.listSync(), hasLength(1));
    });
  });
}

/// Installs a `file_selector` method-channel handler that answers the save
/// dialog call with [selectedPath] (or a cancellation when it is null).
final class _FileSelectorDialogFake {
  _FileSelectorDialogFake(TestDefaultBinaryMessenger messenger)
      : _messenger = messenger {
    _messenger.setMockMethodCallHandler(
      _fileSelectorChannel,
      (MethodCall call) async {
        calls.add(call);
        if (call.method == 'getSavePath') {
          return selectedPath;
        }
        return null;
      },
    );
  }

  final TestDefaultBinaryMessenger _messenger;
  final List<MethodCall> calls = <MethodCall>[];
  String? selectedPath;

  void reset() {
    _messenger.setMockMethodCallHandler(_fileSelectorChannel, null);
  }
}

Future<Directory> _createTempDir() {
  return Directory.systemTemp.createTemp('ak_cet4_export_test_');
}

String _pathIn(Directory directory, String fileName) {
  return '${directory.path}${Platform.pathSeparator}$fileName';
}

List<MethodCall> _mockPlatformChannel(TestDefaultBinaryMessenger messenger) {
  final List<MethodCall> calls = <MethodCall>[];
  messenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (MethodCall call) async {
      calls.add(call);
      return null;
    },
  );
  return calls;
}