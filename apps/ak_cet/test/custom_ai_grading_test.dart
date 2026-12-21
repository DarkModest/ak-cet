import 'dart:io';

import 'package:ak_cet/adapters/ai/ai_grader_port.dart';
import 'package:ak_cet/adapters/assets/flutter_paper_asset_source.dart';
import 'package:ak_cet/adapters/memory/in_memory_ports.dart';
import 'package:ak_cet/app/ak_cet_app.dart';
import 'package:ak_cet/app/ak_cet_controller.dart';
import 'package:ak_cet/ui/results/results_screen.dart';
import 'package:ak_cet/ui/settings/settings_dialog.dart';
import 'package:cet_core/cet_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final class _DiskAssetBundle extends AssetBundle {
  @override
  Future<ByteData> load(String key) {
    final Uint8List bytes = File(key).readAsBytesSync();
    return Future<ByteData>.value(ByteData.sublistView(bytes));
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) {
    return Future<String>.value(File(key).readAsStringSync());
  }

  @override
  void evict(String key) {}
}

final class _FakeAiGrader implements AiGraderPort {
  _FakeAiGrader({
    AiGradeRequestResult? sendResult,
    AiGradeRequestResult? testResult,
  }) : sendResult =
           sendResult ??
           const AiGradeRequestSuccess(
             reply: _validCet4Reply,
             statusCode: 200,
             elapsedMs: 420,
           ),
       testResult =
           testResult ??
           const AiGradeRequestSuccess(
             reply: 'OK',
             statusCode: 200,
             elapsedMs: 310,
           );

  AiGradeRequestResult sendResult;
  AiGradeRequestResult testResult;
  String? lastPrompt;
  String? lastBaseUrl;
  String? lastApiKey;
  String? lastModel;
  int sendCalls = 0;
  int testCalls = 0;

  @override
  Future<AiGradeRequestResult> sendPrompt({
    required String baseUrl,
    required String apiKey,
    required String model,
    required String prompt,
  }) async {
    sendCalls++;
    lastBaseUrl = baseUrl;
    lastApiKey = apiKey;
    lastModel = model;
    lastPrompt = prompt;
    return sendResult;
  }

  @override
  Future<AiGradeRequestResult> testConnection({
    required String baseUrl,
    required String apiKey,
    required String model,
  }) async {
    testCalls++;
    lastBaseUrl = baseUrl;
    lastApiKey = apiKey;
    lastModel = model;
    return testResult;
  }
}

const String _validCet4Reply = '''
Good writing and accurate translation.

```json
{
  "schema": "cet4-ai-grade",
  "version": 1,
  "writing_15": 13,
  "writing_feedback": "Well-structured argument with clear transitions.",
  "translation_15": 12,
  "translation_feedback": "Faithful meaning and natural English phrasing.",
  "confidence": "high"
}
```
''';

Future<AkCetController> _pumpApp(
  WidgetTester tester, {
  UserPreferences preferences = const UserPreferences(),
  _FakeAiGrader? aiGrader,
}) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final InMemoryAppStoragePort storage = InMemoryAppStoragePort(
    initialPreferences: preferences,
  );
  final AkCetController controller = AkCetController(
    FlutterPaperAssetSource(bundle: _DiskAssetBundle()),
    storage,
    InMemoryBiliAudioFetcherPort(),
    InMemoryAudioEnginePort(),
    InMemoryExportPort(),
    enableTicker: false,
    aiGrader: aiGrader ?? _FakeAiGrader(),
  );
  addTearDown(controller.dispose);
  await controller.initialize();
  await tester.pumpWidget(AkCetApp(controller: controller));
  await tester.pumpAndSettle();
  return controller;
}

Future<void> _startStrictMockAndWait(
  WidgetTester tester,
  AkCetController controller,
) async {
  expect(find.text('Start Strict Mock'), findsOneWidget);
  final PaperSummary summary = controller.papers.firstWhere(
    (PaperSummary p) => p.examLevel == ExamLevel.cet4,
  );
  await controller.startExam(summary, const StrictMockMode());
  await tester.pumpAndSettle();
  expect(controller.examState, isNotNull);
}

Future<void> _submitCurrentExamToResults(
  WidgetTester tester,
  AkCetController controller,
) async {
  controller.dispatch(const JumpToSection(SectionKind.writing));
  controller.dispatch(
    const UpdateDraftText(
      section: SectionKind.writing,
      text: 'Consistent daily habits help students succeed.',
    ),
  );
  await tester.pumpAndSettle();
  for (int i = 0; i < 4; i++) {
    if (controller.examState?.phase is GradedPhase) {
      break;
    }
    controller.dispatch(const SubmitAttempt());
    await tester.pumpAndSettle();
  }
  expect(find.byType(ResultsScreen), findsOneWidget);
}

void main() {
  group('OpenAiCompatibleAiGrader helpers', () {
    test('resolveChatCompletionsUri normalizes common URL shapes', () {
      expect(
        OpenAiCompatibleAiGrader.resolveChatCompletionsUri(
          'https://api.example.com/v1',
        ).toString(),
        'https://api.example.com/v1/chat/completions',
      );
      expect(
        OpenAiCompatibleAiGrader.resolveChatCompletionsUri(
          'https://api.example.com/v1/',
        ).toString(),
        'https://api.example.com/v1/chat/completions',
      );
      expect(
        OpenAiCompatibleAiGrader.resolveChatCompletionsUri(
          'https://api.example.com',
        ).toString(),
        'https://api.example.com/v1/chat/completions',
      );
      expect(
        OpenAiCompatibleAiGrader.resolveChatCompletionsUri(
          'https://api.example.com/openai/chat/completions',
        ).toString(),
        'https://api.example.com/openai/chat/completions',
      );
      expect(
        OpenAiCompatibleAiGrader.resolveChatCompletionsUri('ftp://bad/url'),
        isNull,
      );
      expect(
        OpenAiCompatibleAiGrader.resolveChatCompletionsUri(
          'http://api.example.com/v1',
        ),
        isNull,
        reason: 'remote HTTP must be rejected',
      );
      expect(
        OpenAiCompatibleAiGrader.resolveChatCompletionsUri(
          'http://localhost:8080/v1',
        ).toString(),
        'http://localhost:8080/v1/chat/completions',
      );
      expect(
        OpenAiCompatibleAiGrader.resolveChatCompletionsUri(
          'http://127.0.0.1:11434/v1',
        ).toString(),
        'http://127.0.0.1:11434/v1/chat/completions',
      );
      expect(OpenAiCompatibleAiGrader.resolveChatCompletionsUri('   '), isNull);
    });

    test('sendPrompt rejects remote http before any request', () async {
      final OpenAiCompatibleAiGrader grader = OpenAiCompatibleAiGrader();
      final AiGradeRequestResult result = await grader.sendPrompt(
        baseUrl: 'http://api.example.com/v1',
        apiKey: 'sk-test',
        model: 'gpt-test',
        prompt: 'hello',
      );
      expect(result, isA<AiGradeRequestFailure>());
      expect(
        (result as AiGradeRequestFailure).kind,
        AiGradeRequestErrorKind.invalidBaseUrl,
      );
    });

    test('extractReplyText handles string and content block lists', () {
      expect(
        OpenAiCompatibleAiGrader.extractReplyText(<String, Object?>{
          'choices': <Object?>[
            <String, Object?>{
              'message': <String, Object?>{'content': '  hello world  '},
            },
          ],
        }),
        'hello world',
      );
      expect(
        OpenAiCompatibleAiGrader.extractReplyText(<String, Object?>{
          'choices': <Object?>[
            <String, Object?>{
              'message': <String, Object?>{
                'content': <Object?>[
                  <String, Object?>{'type': 'text', 'text': 'part 1 '},
                  <String, Object?>{'type': 'text', 'text': 'part 2'},
                ],
              },
            },
          ],
        }),
        'part 1 part 2',
      );
      expect(OpenAiCompatibleAiGrader.extractReplyText(<String, Object?>{}), isNull);
    });
  });

  testWidgets(
    'title bar level switcher persists defaultExamLevel in preferences',
    (WidgetTester tester) async {
      final AkCetController controller = await _pumpApp(tester);
      expect(controller.prefs.defaultExamLevel, ExamLevel.cet4);

      await tester.tap(find.text('CET-6'));
      await tester.pumpAndSettle();

      expect(controller.prefs.defaultExamLevel, ExamLevel.cet6);
    },
  );

  testWidgets(
    'Settings hides Exam level and Dark Mode description, and configures AI provider',
    (WidgetTester tester) async {
      final _FakeAiGrader fakeAi = _FakeAiGrader();
      final AkCetController controller = await _pumpApp(
        tester,
        aiGrader: fakeAi,
      );

      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsDialog), findsOneWidget);

      // Requested removals.
      expect(find.text('Exam level'), findsNothing);
      expect(find.text('Use low-glare slate surface palette'), findsNothing);

      // Custom provider section starts folded by default.
      expect(find.text('Custom AI Grading Provider'), findsOneWidget);
      expect(find.text('Configured'), findsNothing);
      expect(find.byKey(const Key('aiBaseUrlField')), findsNothing);
      expect(find.byKey(const Key('aiModelField')), findsNothing);

      // Expand to configure provider; model field has no example model name.
      await tester.ensureVisible(find.byKey(const Key('aiProviderHeaderToggle')));
      await tester.tap(find.byKey(const Key('aiProviderHeaderToggle')));
      await tester.pumpAndSettle();
      expect(find.text('gpt-4.1-mini'), findsNothing);
      expect(find.text('Enter model ID'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('aiBaseUrlField')),
        'https://api.example.com/v1',
      );
      await tester.enterText(
        find.byKey(const Key('aiApiKeyField')),
        'sk-secret-1234',
      );
      await tester.enterText(
        find.byKey(const Key('aiModelField')),
        'my-model',
      );
      await tester.pumpAndSettle();

      expect(controller.prefs.hasCustomAiProvider, isTrue);
      expect(find.text('Configured'), findsOneWidget);

      // API key is obscured by default and toggles with Show/Hide.
      final TextField apiKeyField = tester.widget<TextField>(
        find.byKey(const Key('aiApiKeyField')),
      );
      expect(apiKeyField.obscureText, isTrue);
      await tester.ensureVisible(find.text('Show'));
      await tester.tap(find.text('Show'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byKey(const Key('aiApiKeyField'))).obscureText,
        isFalse,
      );

      // Test connection reports HTTP status and latency.
      await tester.ensureVisible(find.byKey(const Key('aiTestConnectionButton')));
      await tester.tap(find.byKey(const Key('aiTestConnectionButton')));
      await tester.pumpAndSettle();
      expect(fakeAi.testCalls, 1);
      expect(find.text('OK · 200 (310ms)'), findsOneWidget);

      // Clear resets all three fields and removes Configured badge.
      await tester.ensureVisible(find.byKey(const Key('aiClearConfigButton')));
      await tester.tap(find.byKey(const Key('aiClearConfigButton')));
      await tester.pumpAndSettle();
      expect(controller.prefs.hasCustomAiProvider, isFalse);
      expect(find.text('Configured'), findsNothing);
    },
  );

  testWidgets(
    'Results shows Grade with AI first when configured and auto-applies score',
    (WidgetTester tester) async {
      final _FakeAiGrader fakeAi = _FakeAiGrader();
      final AkCetController controller = await _pumpApp(
        tester,
        aiGrader: fakeAi,
        preferences: const UserPreferences(
          aiBaseUrl: 'https://api.example.com/v1',
          aiApiKey: 'sk-test',
          aiModel: 'my-model',
        ),
      );

      await _startStrictMockAndWait(tester, controller);
      await _submitCurrentExamToResults(tester, controller);

      // Grade with AI appears in front of Copy AI Prompt in both top bar and card.
      final Finder topGradeBtn = find.byKey(const Key('topGradeWithAiButton'));
      final Finder cardGradeBtn = find.byKey(const Key('cardGradeWithAiButton'));
      expect(topGradeBtn, findsOneWidget);
      expect(cardGradeBtn, findsOneWidget);
      expect(find.text('my-model ready'), findsOneWidget);
      expect(
        tester.getTopLeft(topGradeBtn).dx <
            tester.getTopLeft(find.text('Copy AI Prompt').first).dx,
        isTrue,
      );
      expect(
        tester.getTopLeft(cardGradeBtn).dx <
            tester.getTopLeft(find.text('Copy AI Prompt').last).dx,
        isTrue,
      );

      // Tapping Grade with AI posts the prompt and applies scores automatically.
      await tester.tap(cardGradeBtn);
      await tester.pumpAndSettle();

      expect(fakeAi.sendCalls, 1);
      expect(fakeAi.lastPrompt, isNotNull);
      expect(fakeAi.lastPrompt, contains('cet4-ai-grade'));
      expect(find.text('Writing · AI score 13 / 15'), findsOneWidget);
      expect(find.text('Translation · AI score 12 / 15'), findsOneWidget);
      expect(find.text('AI grading applied (420ms).'), findsOneWidget);
    },
  );

  testWidgets(
    'Results preserves unparseable auto-grade reply in editor with error message',
    (WidgetTester tester) async {
      final _FakeAiGrader fakeAi = _FakeAiGrader(
        sendResult: const AiGradeRequestSuccess(
          reply: 'Here is feedback without a JSON contract block.',
          statusCode: 200,
          elapsedMs: 250,
        ),
      );
      final AkCetController controller = await _pumpApp(
        tester,
        aiGrader: fakeAi,
        preferences: const UserPreferences(
          aiBaseUrl: 'https://api.example.com/v1',
          aiApiKey: 'sk-test',
          aiModel: 'my-model',
        ),
      );

      await _startStrictMockAndWait(tester, controller);
      await _submitCurrentExamToResults(tester, controller);

      await tester.tap(find.byKey(const Key('cardGradeWithAiButton')));
      await tester.pumpAndSettle();

      final TextField field = tester.widget<TextField>(
        find.byKey(const Key('aiGradeReplyField')),
      );
      expect(
        field.controller?.text,
        'Here is feedback without a JSON contract block.',
      );
      expect(
        find.textContaining('No grading-contract block was found'),
        findsOneWidget,
      );
      expect(controller.activeAiGrade, isNull);
    },
  );

  testWidgets(
    'Results keeps copy-only layout when custom AI provider is not configured',
    (WidgetTester tester) async {
      final AkCetController controller = await _pumpApp(tester);

      await _startStrictMockAndWait(tester, controller);
      await _submitCurrentExamToResults(tester, controller);

      expect(find.byKey(const Key('topGradeWithAiButton')), findsNothing);
      expect(find.byKey(const Key('cardGradeWithAiButton')), findsNothing);
      expect(find.text('Copy AI Prompt'), findsWidgets);
      expect(find.text('Apply AI Grade'), findsOneWidget);
    },
  );
}
