import 'dart:convert';

import 'package:ak_cet4/adapters/assets/flutter_paper_asset_source.dart';
import 'package:cet4_core/cet4_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final class _MapBundle extends CachingAssetBundle {
  _MapBundle(this._assets);

  final Map<String, String> _assets;

  @override
  Future<ByteData> load(String key) async {
    final String? content = _assets[key];
    if (content == null) {
      throw FlutterError('Missing test asset: $key');
    }
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(content)));
  }
}

String _index(String level) => '''
[
  {
    "id": "guard_paper_1",
    "level": "$level",
    "title": "Guard Fixture",
    "session": "2026.06",
    "set": 1,
    "format": "modern",
    "source_mode": "fixture",
    "listening_mode": "none",
    "shared_reading_from": null,
    "bili_page": "none",
    "answer_source": "fixture",
    "path": "guard_paper_1.txt"
  }
]
''';

String _paper(String metaLevel) => '''
=== META ===
id: guard_paper_1
title: Guard Fixture
session: 2026.06
set: 1
level: $metaLevel
format: modern
source_mode: fixture
listening_mode: none
bili_page: none
answer_source: fixture

=== WRITING ===
Write a short paragraph about campus life for this guard fixture.

=== TRANSLATION ===
这是用于级别守卫测试的中文翻译原文，长度足以通过最短长度检查。

=== KEYS:Reading ===
''';

void main() {
  test('index and META level disagreement fails at load time', () async {
    final FlutterPaperAssetSource source = FlutterPaperAssetSource(
      basePath: 'assets/papers',
      bundle: _MapBundle(<String, String>{
        'assets/papers/papers_index.json': _index('cet6'),
        'assets/papers/guard_paper_1.txt': _paper('cet4'),
      }),
    );

    await expectLater(
      source.resolveFullPaper(const PaperId('guard_paper_1')),
      throwsFormatException,
    );
  });

  test('a matching level resolves with that level profile', () async {
    final FlutterPaperAssetSource source = FlutterPaperAssetSource(
      bundle: _MapBundle(<String, String>{
        'assets/papers/papers_index.json': _index('cet6'),
        'assets/papers/guard_paper_1.txt': _paper('cet6'),
      }),
    );

    final ExamPaper paper =
        await source.resolveFullPaper(const PaperId('guard_paper_1'));
    expect(paper.summary.examLevel, ExamLevel.cet6);
    expect(paper.profile.listeningLimit.value, 1800000);
  });
}
