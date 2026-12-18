import 'package:cet4_core/cet4_core.dart';
import 'package:flutter/services.dart';

final class FlutterPaperAssetSource implements PaperAssetSource {
  FlutterPaperAssetSource({
    AssetBundle? bundle,
    this.basePath = 'assets/papers',
  }) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final String basePath;

  List<PaperSummary>? _cachedSummaries;
  Map<PaperId, PaperSummary>? _summariesById;
  final Map<PaperId, String> _rawTextCache = <PaperId, String>{};
  final Map<PaperId, ExamPaper> _resolvedCache = <PaperId, ExamPaper>{};

  @override
  Future<String> loadIndexJson() {
    return _bundle.loadString(_joinPath('papers_index.json'));
  }

  @override
  Future<String> loadPaperText(String relativePath) {
    return _bundle.loadString(_joinPath(relativePath));
  }

  Future<List<PaperSummary>> loadAllSummaries() async {
    final List<PaperSummary>? cached = _cachedSummaries;
    if (cached != null) {
      return cached;
    }
    final String jsonString = await loadIndexJson();
    final List<PaperSummary> parsed = List<PaperSummary>.unmodifiable(
      PaperCorpusParser.parseIndex(jsonString),
    );
    _cachedSummaries = parsed;
    _summariesById = <PaperId, PaperSummary>{
      for (final PaperSummary summary in parsed) summary.id: summary,
    };
    return parsed;
  }

  Future<ExamPaper> resolveFullPaper(PaperId id) async {
    final ExamPaper? cached = _resolvedCache[id];
    if (cached != null) {
      return cached;
    }
    await loadAllSummaries();
    final Map<PaperId, PaperSummary> byId =
        _summariesById ?? const <PaperId, PaperSummary>{};
    await _ensureRawWithDependencies(id, byId, <PaperId>{});

    final ExamPaper resolved = PaperCorpusParser.resolvePaper(
      id: id,
      rawById: _rawTextCache,
      indexLevels: <PaperId, ExamLevel>{
        for (final PaperSummary summary in byId.values)
          summary.id: summary.examLevel,
      },
    );
    _resolvedCache[id] = resolved;
    return resolved;
  }

  Future<void> _ensureRawWithDependencies(
    PaperId id,
    Map<PaperId, PaperSummary> byId,
    Set<PaperId> visiting,
  ) async {
    if (!visiting.add(id)) {
      return;
    }
    try {
      String? raw = _rawTextCache[id];
      final PaperSummary? summary = byId[id];
      if (raw == null) {
        if (summary == null || summary.path.isEmpty) {
          throw FormatException('Unknown paper id or missing path: ${id.value}');
        }
        raw = await loadPaperText(summary.path);
        _rawTextCache[id] = raw;
      }

      final Set<PaperId> deps = <PaperId>{};
      final PaperId? sharedReading = summary?.sharedReadingFrom;
      if (sharedReading != null) {
        deps.add(sharedReading);
      }
      deps.addAll(_extractMetaDependencies(raw));

      for (final PaperId dep in deps) {
        await _ensureRawWithDependencies(dep, byId, visiting);
      }
    } finally {
      visiting.remove(id);
    }
  }

  static Set<PaperId> _extractMetaDependencies(String rawText) {
    final Set<PaperId> deps = <PaperId>{};
    bool inMeta = false;
    final String normalized =
        rawText.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    for (final String rawLine in normalized.split('\n')) {
      final String line = rawLine.trim();
      if (line.startsWith('===') && line.endsWith('===')) {
        final String header = line.substring(3, line.length - 3).trim();
        if (header == 'META') {
          inMeta = true;
          continue;
        }
        if (inMeta) {
          break;
        }
        continue;
      }
      if (!inMeta) {
        continue;
      }
      final int colon = line.indexOf(':');
      if (colon < 0) {
        continue;
      }
      final String key = line.substring(0, colon).trim();
      final String value = line.substring(colon + 1).trim();
      if (key == 'shared_reading_from' &&
          value.isNotEmpty &&
          value != 'null' &&
          value != 'none') {
        deps.add(PaperId(value));
      }
    }
    return deps;
  }

  String _joinPath(String relativePath) {
    final String cleanBase = basePath.endsWith('/')
        ? basePath.substring(0, basePath.length - 1)
        : basePath;
    final String cleanRel =
        relativePath.startsWith('/') ? relativePath.substring(1) : relativePath;
    return '$cleanBase/$cleanRel';
  }
}
