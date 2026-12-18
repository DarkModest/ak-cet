import 'dart:io';

import 'package:cet_core/cet_core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// [ExportPort] implementation using `file_selector` save dialogs on desktop,
/// `share_plus` temporary-file sharing fallback on mobile, and [Clipboard].
final class PlatformExportPort implements ExportPort {
  const PlatformExportPort({
    this._saveLocationProvider,
    this._tempDirectoryProvider,
    this._shareProvider,
    this._clipboardSetter,
  });

  static const XTypeGroup _markdownTypeGroup = XTypeGroup(
    label: 'Markdown',
    extensions: <String>['md'],
    uniformTypeIdentifiers: <String>['net.daringfireball.markdown'],
  );

  static const XTypeGroup _jsonTypeGroup = XTypeGroup(
    label: 'JSON',
    extensions: <String>['json'],
    uniformTypeIdentifiers: <String>['public.json'],
  );

  final Future<FileSaveLocation?> Function({
    List<XTypeGroup> acceptedTypeGroups,
    String? suggestedName,
  })? _saveLocationProvider;
  final Future<Directory> Function()? _tempDirectoryProvider;
  final Future<ShareResult> Function(ShareParams params)? _shareProvider;
  final Future<void> Function(ClipboardData data)? _clipboardSetter;

  @override
  Future<ExportOutcome> exportMarkdown({
    required String suggestedFileName,
    required String content,
  }) {
    return _exportTextFile(
      suggestedFileName: suggestedFileName,
      content: content,
      acceptedTypeGroups: const <XTypeGroup>[_markdownTypeGroup],
    );
  }

  @override
  Future<ExportOutcome> exportJson({
    required String suggestedFileName,
    required String content,
  }) {
    return _exportTextFile(
      suggestedFileName: suggestedFileName,
      content: content,
      acceptedTypeGroups: const <XTypeGroup>[_jsonTypeGroup],
    );
  }

  Future<ExportOutcome> _exportTextFile({
    required String suggestedFileName,
    required String content,
    required List<XTypeGroup> acceptedTypeGroups,
  }) async {
    try {
      final FileSaveLocation? location = await _pickSaveLocation(
        suggestedName: suggestedFileName,
        acceptedTypeGroups: acceptedTypeGroups,
      );
      if (location == null) {
        return const ExportCancelled();
      }
      final File outFile = File(location.path);
      await outFile.writeAsString(content);
      return ExportSaved(location: outFile.path);
    } on UnimplementedError {
      return _shareViaTempFile(
        suggestedFileName: suggestedFileName,
        content: content,
      );
    } on UnsupportedError {
      return _shareViaTempFile(
        suggestedFileName: suggestedFileName,
        content: content,
      );
    } catch (error) {
      return ExportFailed(message: error.toString());
    }
  }

  Future<FileSaveLocation?> _pickSaveLocation({
    required List<XTypeGroup> acceptedTypeGroups,
    required String suggestedName,
  }) {
    final Future<FileSaveLocation?> Function({
      List<XTypeGroup> acceptedTypeGroups,
      String? suggestedName,
    })? custom = _saveLocationProvider;
    if (custom != null) {
      return custom(
        acceptedTypeGroups: acceptedTypeGroups,
        suggestedName: suggestedName,
      );
    }
    return getSaveLocation(
      acceptedTypeGroups: acceptedTypeGroups,
      suggestedName: suggestedName,
    );
  }

  Future<ExportOutcome> _shareViaTempFile({
    required String suggestedFileName,
    required String content,
  }) async {
    try {
      final Directory tempDir = await (_tempDirectoryProvider ??
          getTemporaryDirectory)();
      final File tempFile = File(p.join(tempDir.path, suggestedFileName));
      await tempFile.writeAsString(content);

      final ShareParams params = ShareParams(
        files: <XFile>[XFile(tempFile.path)],
      );
      final ShareResult result = await (_shareProvider ??
          SharePlus.instance.share)(params);

      switch (result.status) {
        case ShareResultStatus.dismissed:
          return const ExportCancelled();
        case ShareResultStatus.success:
          return ExportSaved(location: tempFile.path);
        case ShareResultStatus.unavailable:
          return const ExportFailed(
            message:
                'Sharing is unavailable on this platform; copy the report instead.',
          );
      }
    } catch (error) {
      return ExportFailed(message: error.toString());
    }
  }

  @override
  Future<void> copyToClipboard(String text) {
    final Future<void> Function(ClipboardData data) setter =
        _clipboardSetter ?? Clipboard.setData;
    return setter(ClipboardData(text: text));
  }
}
