import 'dart:convert';

import 'package:ak_cet/adapters/assets/flutter_paper_asset_source.dart';
import 'package:ak_cet/adapters/memory/in_memory_ports.dart';
import 'package:ak_cet/app/ak_cet_app.dart';
import 'package:ak_cet/app/ak_cet_controller.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final class _TestAssetBundle extends CachingAssetBundle {
  _TestAssetBundle(this._files);

  final Map<String, String> _files;

  @override
  Future<ByteData> load(String key) async {
    final String? content = _files[key];
    if (content == null) {
      throw StateError('Missing test asset: $key');
    }
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(content)));
  }
}

Map<String, Object?> _entry({
  required String id,
  required String title,
  required int set,
  required String listeningMode,
  required String? sharedReadingFrom,
  required bool hasListeningKeys,
  required bool hasReadingKeys,
  String? keysState,
  int? listeningKeysCount,
  int? readingKeysCount,
}) {
  final Map<String, Object?> entry = <String, Object?>{
    'id': id,
    'title': title,
    'session': '2022.09',
    'set': set,
    'format': 'modern',
    'source_mode': 'synthetic',
    'listening_mode': listeningMode,
    'shared_reading_from': sharedReadingFrom,
    'bili_page': listeningMode == 'standard' ? 19 : 'none',
    'answer_source': 'synthetic fixture',
    'has_listening_keys': hasListeningKeys,
    'has_reading_keys': hasReadingKeys,
    'has_ref_writing': false,
    'has_ref_translation': false,
    'path': '$id.txt',
    'warnings': <String>[],
  };
  if (keysState != null) {
    entry['keys_state'] = keysState;
  }
  if (listeningKeysCount != null) {
    entry['listening_keys_count'] = listeningKeysCount;
  }
  if (readingKeysCount != null) {
    entry['reading_keys_count'] = readingKeysCount;
  }
  return entry;
}

String _raw(String id, String listeningMode, String? sharedReadingFrom) {
  return '''
=== META ===
id: $id
title: Synthetic $id
session: 2022.09
set: 1
format: modern
source_mode: synthetic
listening_mode: $listeningMode
${sharedReadingFrom == null ? '' : 'shared_reading_from: $sharedReadingFrom'}
bili_page: none
answer_source: synthetic fixture

=== WRITING ===
Write a short essay.
''';
}

Future<void> _pumpLibrary(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1200, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  const String sourceId = 'shared_src_2022_09_1';
  const String childId = 'shared_child_2022_09_2';
  const String keylessId = 'keyless_2022_09_3';
  const String partialId = 'partial_keys_2022_09_4';
  final String index = jsonEncode(<Map<String, Object?>>[
    _entry(
      id: sourceId,
      title: 'Shared Source 2022',
      set: 1,
      listeningMode: 'standard',
      sharedReadingFrom: null,
      hasListeningKeys: true,
      hasReadingKeys: true,
    ),
    _entry(
      id: childId,
      title: 'Shared Child 2022',
      set: 2,
      listeningMode: 'standard',
      sharedReadingFrom: sourceId,
      hasListeningKeys: false,
      hasReadingKeys: false,
    ),
    _entry(
      id: keylessId,
      title: 'True Keyless Paper',
      set: 3,
      listeningMode: 'none',
      sharedReadingFrom: null,
      hasListeningKeys: false,
      hasReadingKeys: false,
    ),
    _entry(
      id: partialId,
      title: 'Partial Keys Paper',
      set: 4,
      listeningMode: 'standard',
      sharedReadingFrom: null,
      hasListeningKeys: true,
      hasReadingKeys: true,
      keysState: 'partial',
      listeningKeysCount: 24,
      readingKeysCount: 29,
    ),
  ]);

  final FlutterPaperAssetSource source = FlutterPaperAssetSource(
    bundle: _TestAssetBundle(<String, String>{
      'assets/papers/papers_index.json': index,
      'assets/papers/$sourceId.txt': _raw(sourceId, 'standard', null),
      'assets/papers/$childId.txt': _raw(childId, 'standard', sourceId),
      'assets/papers/$keylessId.txt': _raw(keylessId, 'none', null),
      'assets/papers/$partialId.txt': _raw(partialId, 'standard', null),
    }),
  );
  final InMemoryAudioEnginePort audioEngine = InMemoryAudioEnginePort();
  final AkCetController controller = AkCetController(
    source,
    InMemoryAppStoragePort(),
    InMemoryBiliAudioFetcherPort(),
    audioEngine,
    InMemoryExportPort(),
    enableTicker: false,
  );
  addTearDown(controller.dispose);
  addTearDown(audioEngine.dispose);

  await controller.initialize();
  await tester.pumpWidget(AkCetApp(controller: controller));
  await tester.pumpAndSettle();
}

Future<void> _selectSet(
  WidgetTester tester, {
  required String currentLabel,
  required int set,
}) async {
  await tester.tap(find.text(currentLabel).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Set $set').last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shared-key paper does not show No Keys', (
    WidgetTester tester,
  ) async {
    await _pumpLibrary(tester);

    await tester.tap(find.text('YEAR'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2022').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('09').last);
    await tester.pumpAndSettle();

    await _selectSet(tester, currentLabel: 'Set NO.', set: 1);
    expect(find.text('September 2022 · Paper 1'), findsOneWidget);
    expect(find.text('No Keys'), findsNothing);

    await _selectSet(tester, currentLabel: 'Set 1', set: 2);
    expect(find.text('September 2022 · Paper 2'), findsOneWidget);
    expect(find.text('No Keys'), findsNothing);
    expect(find.text('No Listening Keys'), findsOneWidget);

    await _selectSet(tester, currentLabel: 'Set 2', set: 3);
    expect(find.text('September 2022 · Paper 3'), findsOneWidget);
    expect(find.text('No Keys'), findsOneWidget);

    await _selectSet(tester, currentLabel: 'Set 3', set: 4);
    expect(find.text('September 2022 · Paper 4'), findsOneWidget);
    expect(find.text('Partial keys (L 24/25 · R 29/30)'), findsOneWidget);
    expect(find.text('No Keys'), findsNothing);
  });
}
