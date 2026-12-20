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

  static final RegExp _windowsReservedNameRe = RegExp(
    r'^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\..*)?$',
    caseSensitive: false,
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
      await _writeFileAtomically(outFile, content);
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
    File? tempFile;
    try {
      final Directory tempDir = await (_tempDirectoryProvider ??
          getTemporaryDirectory)();
      final String safeName = _sanitizeTempFileName(suggestedFileName);
      final File target = File(p.join(tempDir.path, safeName));
      final String canonicalTemp = p.canonicalize(tempDir.path);
      final String canonicalTarget = p.canonicalize(target.path);
      if (!p.isWithin(canonicalTemp, canonicalTarget)) {
        throw ArgumentError.value(
          suggestedFileName,
          'suggestedFileName',
          'Sanitized export path escapes temporary directory',
        );
      }
      tempFile = target;
      await _writeFileAtomically(target, content);

      final ShareParams params = ShareParams(
        files: <XFile>[XFile(target.path)],
      );
      final ShareResult result = await (_shareProvider ??
          SharePlus.instance.share)(params);

      switch (result.status) {
        case ShareResultStatus.dismissed:
          await _deleteFileBestEffort(target);
          return const ExportCancelled();
        case ShareResultStatus.success:
          return ExportSaved(location: target.path);
        case ShareResultStatus.unavailable:
          await _deleteFileBestEffort(target);
          return const ExportFailed(
            message:
                'Sharing is unavailable on this platform; copy the report instead.',
          );
      }
    } catch (error) {
      if (tempFile != null) {
        await _deleteFileBestEffort(tempFile);
      }
      return ExportFailed(message: error.toString());
    }
  }

  static Future<void> _writeFileAtomically(File target, String content) async {
    final String stamp =
        '${pid}_${DateTime.now().microsecondsSinceEpoch}';
    final File tmpFile = File('${target.path}.tmp.$stamp');
    final File backupFile = File('${target.path}.bak.$stamp');
    await tmpFile.writeAsString(content, flush: true);
    bool hadExisting = false;
    try {
      if (await target.exists()) {
        await target.rename(backupFile.path);
        hadExisting = true;
      }
      await tmpFile.rename(target.path);
    } catch (_) {
      if (hadExisting && await backupFile.exists() && !await target.exists()) {
        await backupFile.rename(target.path);
      }
      await _deleteFileBestEffort(tmpFile);
      rethrow;
    }
    if (hadExisting) {
      await _deleteFileBestEffort(backupFile);
    }
  }

  static Future<void> _deleteFileBestEffort(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Best-effort temp/backup cleanup.
    }
  }

  static String _sanitizeTempFileName(String name) {
    final String base = p.posix.basename(name.replaceAll('\\', '/'));
    String cleaned = base
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_')
        .replaceAll('..', '_')
        .trim();
    cleaned = cleaned.replaceAll(RegExp(r'^[.\s]+|[.\s]+$'), '');
    if (cleaned.isEmpty) {
      return 'export.txt';
    }
    if (_windowsReservedNameRe.hasMatch(cleaned)) {
      return '_$cleaned';
    }
    return cleaned;
  }

  @override
  Future<void> copyToClipboard(String text) {
    final Future<void> Function(ClipboardData data) setter =
        _clipboardSetter ?? Clipboard.setData;
    return setter(ClipboardData(text: text));
  }
}
