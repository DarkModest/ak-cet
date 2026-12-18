import 'dart:convert';

import 'package:ak_cet4/adapters/assets/flutter_paper_asset_source.dart';
import 'package:ak_cet4/adapters/memory/in_memory_ports.dart';
import 'package:ak_cet4/app/ak_cet4_app.dart';
import 'package:ak_cet4/app/ak_cet4_controller.dart';
import 'package:cet_core/cet_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('listening shortcuts pick, eliminate, clear, step, and pause',
      (WidgetTester tester) async {
    final AkCetController controller = await _pumpExam(tester);

    controller.dispatch(const JumpToSection(SectionKind.listening));
    await tester.pump();
    await _focusExam(tester);
    expect(_activeQuestion(controller), const QuestionNum(1));

    // Digits 1..4 and letters A..D both pick options.
    await _sendKey(tester, LogicalKeyboardKey.digit1);
    expect(_state(controller).listeningAnswers[const QuestionNum(1)], 'A');
    await _sendKey(tester, LogicalKeyboardKey.keyC);
    expect(_state(controller).listeningAnswers[const QuestionNum(1)], 'C');
    await _sendKey(tester, LogicalKeyboardKey.digit4);
    expect(_state(controller).listeningAnswers[const QuestionNum(1)], 'D');
    await _sendKey(tester, LogicalKeyboardKey.keyA);
    expect(_state(controller).listeningAnswers[const QuestionNum(1)], 'A');

    // ArrowRight steps to the next question.
    await _sendKey(tester, LogicalKeyboardKey.arrowRight);
    expect(_activeQuestion(controller), const QuestionNum(2));

    await _sendKey(tester, LogicalKeyboardKey.digit2);
    expect(_state(controller).listeningAnswers[const QuestionNum(2)], 'B');

    // Shift+A and Shift+1 toggle elimination.
    await _sendShiftedKey(tester, LogicalKeyboardKey.keyA);
    expect(_state(controller).eliminations[const QuestionNum(2)], contains('A'));
    await _sendShiftedKey(tester, LogicalKeyboardKey.digit1);
    expect(
      _state(controller).eliminations[const QuestionNum(2)],
      isNot(contains('A')),
    );
    await _sendShiftedKey(tester, LogicalKeyboardKey.digit3);
    expect(_state(controller).eliminations[const QuestionNum(2)], contains('C'));

    // Backspace and Delete clear the current answer.
    await _sendKey(tester, LogicalKeyboardKey.backspace);
    expect(
      _state(controller).listeningAnswers.containsKey(const QuestionNum(2)),
      isFalse,
    );
    await _sendKey(tester, LogicalKeyboardKey.digit3);
    expect(_state(controller).listeningAnswers[const QuestionNum(2)], 'C');
    await _sendKey(tester, LogicalKeyboardKey.delete);
    expect(
      _state(controller).listeningAnswers.containsKey(const QuestionNum(2)),
      isFalse,
    );

    // Enter steps to the next question.
    await _sendKey(tester, LogicalKeyboardKey.enter);
    expect(_activeQuestion(controller), const QuestionNum(3));

    // Unmodified F is not a valid listening option, Shift+F toggles the flag.
    await _sendKey(tester, LogicalKeyboardKey.keyF);
    expect(
      _state(controller).listeningAnswers.containsKey(const QuestionNum(3)),
      isFalse,
    );
    await _sendShiftedKey(tester, LogicalKeyboardKey.keyF);
    expect(_state(controller).flaggedQuestions, contains(const QuestionNum(3)));
    await _sendShiftedKey(tester, LogicalKeyboardKey.keyF);
    expect(
      _state(controller).flaggedQuestions,
      isNot(contains(const QuestionNum(3))),
    );

    // P toggles the pause veil while running a listening section.
    await _sendKey(tester, LogicalKeyboardKey.keyP);
    expect(_state(controller).phase, isA<PausedVeilPhase>());
    await _focusExam(tester);
    await _sendKey(tester, LogicalKeyboardKey.keyP);
    expect(_state(controller).phase, isA<RunningPhase>());
    expect(_activeQuestion(controller), const QuestionNum(3));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('careful reading shortcuts mirror the listening shortcuts',
      (WidgetTester tester) async {
    final AkCetController controller = await _pumpExam(tester);

    controller.dispatch(const JumpToSection(SectionKind.reading));
    await tester.pump();
    controller.dispatch(const SwitchReadingSubType(ReadingSubType.careful));
    await tester.pump();
    await _focusExam(tester);
    expect(_activeQuestion(controller), const QuestionNum(46));

    await _sendKey(tester, LogicalKeyboardKey.digit2);
    expect(_state(controller).readingAnswers[const QuestionNum(46)], 'B');
    await _sendKey(tester, LogicalKeyboardKey.keyD);
    expect(_state(controller).readingAnswers[const QuestionNum(46)], 'D');

    await _sendShiftedKey(tester, LogicalKeyboardKey.keyA);
    expect(_state(controller).eliminations[const QuestionNum(46)], contains('A'));
    await _sendShiftedKey(tester, LogicalKeyboardKey.digit1);
    expect(
      _state(controller).eliminations[const QuestionNum(46)],
      isNot(contains('A')),
    );

    // ArrowRight and Enter step within the careful questions.
    await _sendKey(tester, LogicalKeyboardKey.arrowRight);
    expect(_activeQuestion(controller), const QuestionNum(47));
    await _sendKey(tester, LogicalKeyboardKey.digit1);
    expect(_state(controller).readingAnswers[const QuestionNum(47)], 'A');
    await _sendKey(tester, LogicalKeyboardKey.backspace);
    expect(
      _state(controller).readingAnswers.containsKey(const QuestionNum(47)),
      isFalse,
    );

    await _sendShiftedKey(tester, LogicalKeyboardKey.keyF);
    expect(_state(controller).flaggedQuestions, contains(const QuestionNum(47)));

    // P still toggles the pause veil in careful reading.
    await _sendKey(tester, LogicalKeyboardKey.keyP);
    expect(_state(controller).phase, isA<PausedVeilPhase>());
    await _focusExam(tester);
    await _sendKey(tester, LogicalKeyboardKey.keyP);
    expect(_state(controller).phase, isA<RunningPhase>());

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('cloze F picks a word-bank option and Shift+F flags instead',
      (WidgetTester tester) async {
    final AkCetController controller = await _pumpExam(tester);

    controller.dispatch(const JumpToSection(SectionKind.reading));
    await tester.pump();
    controller.dispatch(const SwitchReadingSubType(ReadingSubType.cloze));
    await tester.pump();
    await _focusExam(tester);
    expect(_activeQuestion(controller), const QuestionNum(26));

    // F is a valid word-bank letter: plain F picks it and must not flag.
    await _sendKey(tester, LogicalKeyboardKey.keyF);
    expect(_state(controller).readingAnswers[const QuestionNum(26)], 'F');
    expect(_state(controller).flaggedQuestions, isEmpty);

    // Shift+F toggles the flag for the same question.
    await _sendShiftedKey(tester, LogicalKeyboardKey.keyF);
    expect(_state(controller).flaggedQuestions, contains(const QuestionNum(26)));
    await _sendShiftedKey(tester, LogicalKeyboardKey.keyF);
    expect(
      _state(controller).flaggedQuestions,
      isNot(contains(const QuestionNum(26))),
    );

    // In match reading, P picks paragraph P instead of pausing the exam.
    controller.dispatch(const SwitchReadingSubType(ReadingSubType.match));
    await tester.pump();
    await _focusExam(tester);
    expect(_activeQuestion(controller), const QuestionNum(36));
    await _sendKey(tester, LogicalKeyboardKey.keyP);
    expect(_state(controller).readingAnswers[const QuestionNum(36)], 'P');
    expect(_state(controller).phase, isA<RunningPhase>());

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('focused writing editor isolates exam shortcuts',
      (WidgetTester tester) async {
    final AkCetController controller = await _pumpExam(tester);
    expect(_state(controller).phase, isA<RunningPhase>());
    expect(
      (_state(controller).phase as RunningPhase).section,
      SectionKind.writing,
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(_focusedEditableText(), isNotNull);

    final ExamState before = _state(controller);
    await _sendKey(tester, LogicalKeyboardKey.keyF);
    await _sendKey(tester, LogicalKeyboardKey.keyP);
    await _sendKey(tester, LogicalKeyboardKey.digit1);
    await _sendKey(tester, LogicalKeyboardKey.arrowRight);
    await _sendShiftedKey(tester, LogicalKeyboardKey.keyF);

    final ExamState after = _state(controller);
    expect(after.phase, isA<RunningPhase>());
    expect((after.phase as RunningPhase).activeQuestion, isNull);
    expect(after.flaggedQuestions, isEmpty);
    expect(after.listeningAnswers, isEmpty);
    expect(after.readingAnswers, isEmpty);
    expect(after.eliminations, isEmpty);
    expect(after.writingDraft, before.writingDraft);
    expect(_focusedEditableText(), isNotNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('strict mock disables spellcheck in writing and translation',
      (WidgetTester tester) async {
    final AkCetController controller = await _pumpExam(tester);

    _expectStrictSpellCheckDisabled(tester);

    controller.dispatch(const JumpToSection(SectionKind.translation));
    await tester.pump();
    expect(
      (_state(controller).phase as RunningPhase).section,
      SectionKind.translation,
    );
    _expectStrictSpellCheckDisabled(tester);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Future<AkCetController> _pumpExam(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final AkCetController controller = AkCetController(
    FlutterPaperAssetSource(bundle: _TestAssetBundle()),
    InMemoryAppStoragePort(),
    InMemoryBiliAudioFetcherPort(),
    InMemoryAudioEnginePort(),
    InMemoryExportPort(),
    enableTicker: false,
  );
  addTearDown(controller.dispose);

  await controller.initialize();
  expect(controller.papers, hasLength(1));
  await controller.startExam(
    controller.papers.single,
    const StrictMockMode(),
  );
  expect(controller.examState?.paper, isNotNull);

  await tester.pumpWidget(AkCetApp(controller: controller));
  await tester.pump();
  return controller;
}

Future<void> _focusExam(WidgetTester tester) async {
  final BuildContext scaffoldContext =
      tester.element(find.byType(Scaffold).first);
  final FocusNode shortcutsNode = Focus.of(scaffoldContext);
  final Iterable<FocusNode> focusable = shortcutsNode.traversalDescendants;
  expect(focusable, isNotEmpty);
  focusable.first.requestFocus();
  await tester.pump();
  final FocusNode? primary = FocusManager.instance.primaryFocus;
  expect(primary, isNotNull);
  expect(primary!.ancestors, contains(shortcutsNode));
}

Future<void> _sendKey(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
}

Future<void> _sendShiftedKey(
  WidgetTester tester,
  LogicalKeyboardKey key,
) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
}

void _expectStrictSpellCheckDisabled(WidgetTester tester) {
  final TextField field = tester.widget<TextField>(find.byType(TextField));
  expect(field.autocorrect, isFalse);
  expect(field.enableSuggestions, isFalse);
  final SpellCheckConfiguration? fieldConfig = field.spellCheckConfiguration;
  expect(fieldConfig, isNotNull);
  expect(fieldConfig!.spellCheckEnabled, isFalse);

  final EditableText editable =
      tester.widget<EditableText>(find.byType(EditableText));
  expect(editable.autocorrect, isFalse);
  expect(editable.enableSuggestions, isFalse);
  final SpellCheckConfiguration? editableConfig =
      editable.spellCheckConfiguration;
  expect(editableConfig, isNotNull);
  expect(editableConfig!.spellCheckEnabled, isFalse);
}

EditableText? _focusedEditableText() {
  final BuildContext? focusContext = FocusManager.instance.primaryFocus?.context;
  if (focusContext == null) {
    return null;
  }
  if (focusContext.widget is EditableText) {
    return focusContext.widget as EditableText;
  }
  return focusContext.findAncestorWidgetOfExactType<EditableText>();
}

ExamState _state(AkCetController controller) => controller.examState!;

QuestionNum? _activeQuestion(AkCetController controller) {
  final ExamPhase phase = _state(controller).phase;
  return phase is RunningPhase ? phase.activeQuestion : null;
}

final class _TestAssetBundle extends CachingAssetBundle {
  static const String _indexJson = '''
[
  {
    "id": "mock_2026_06_1",
    "title": "Mock CET-4 Focus Paper",
    "session": "2026.06",
    "set": 1,
    "format": "modern",
    "source_mode": "synthetic",
    "listening_mode": "standard",
    "shared_reading_from": null,
    "bili_page": "none",
    "answer_source": "synthetic",
    "has_listening_keys": true,
    "has_reading_keys": true,
    "has_ref_writing": true,
    "has_ref_translation": true,
    "path": "mock_2026_06_1.txt",
    "warnings": []
  }
]
''';

  static const String _paperText = '''
=== META ===
id: mock_2026_06_1
title: Mock CET-4 Focus Paper
session: 2026.06
set: 1
format: modern
source_mode: synthetic
listening_mode: standard
bili_page: none
answer_source: synthetic
shared_reading_from: null

=== WRITING ===
Some universities ask students to write about the value of campus libraries. Write an essay on this topic in at least 120 words.

=== LISTENING:Section A ===
1.
A) She lost her campus card.
B) She missed the morning lecture.
C) She forgot the assignment deadline.
D) She failed the driving test.
2.
A) In the library.
B) In the cafeteria.
C) In the gym.
D) In the dormitory.
3.
A) The professor will extend the deadline.
B) The professor will cancel the exam.
C) The professor will change the textbook.
D) The professor will add a new lecture.

=== READING:Cloze ===
Many students find that a regular study routine [26] their academic performance. A balanced schedule helps them [27] their time wisely, and they can [28] new material more easily. Teachers often [29] students to ask questions in class. When learners [30] their goals clearly, they are more likely to [31] steady progress. Group discussion can [32] different viewpoints, and reflection allows students to [33] their own mistakes. A supportive environment will [34] confidence, while honest feedback helps learners [35] their weaknesses.

=== READING:ClozeBank ===
A) affect
B) allocate
C) absorb
D) encourage
E) define
F) factor
G) make
H) reveal
I) recognize
J) build
K) address
L) improve
M) maintain
N) observe
O) support

=== READING:Match:Passages ===
A) Campus libraries provide quiet study spaces for students who need to concentrate.
B) Digital archives give students access to journals that the library does not stock physically.
C) Librarians offer workshops on citation tools and research methods.
D) Group study rooms allow students to discuss projects without disturbing others.
E) Interlibrary loans bring rare books from partner universities within a week.
F) Extended opening hours during exam weeks help students manage tight schedules.
G) A book-repair service keeps old volumes available for future readers.
H) Reading clubs encourage students to explore subjects outside their major.
M) The library's media centre lends cameras and audio recorders for class projects.
P) Volunteer guides introduce new students to the catalogue and the building layout.

=== READING:Match:Statements ===
36. It offers equipment that students can borrow for coursework.
37. It teaches students how to cite sources properly.
38. It keeps materials from other universities accessible.
39. It gives students a place to prepare for examinations.
40. It helps preserve worn-out books.

=== READING:Careful:Passage 1 ===
Sleep is essential for learning. During deep sleep, the brain consolidates memories formed during the day. Students who sleep well tend to remember new vocabulary and formulas more accurately. Researchers also note that sleep improves mood and attention, which are both important for classroom performance.

46. What happens to memories during deep sleep?
A) They are deleted.
B) They are consolidated.
C) They are translated.
D) They are ignored.
47. What does sleep improve according to the passage?
A) Only physical strength.
B) Mood and attention.
C) Appetite only.
D) Handwriting only.

=== TRANSLATION ===
随着校园生活节奏的加快，合理安排时间对大学生尤为重要。

=== KEYS:Listening ===
1: B
2: C
3: A

=== KEYS:Reading ===
26: A
27: B
28: C
29: D
30: E
31: F
32: H
33: I
34: O
35: K
36: P
37: C
38: E
39: A
40: G
46: B
47: B
''';

  @override
  Future<ByteData> load(String key) async {
    final String? text = _assetFor(key);
    if (text == null) {
      throw FlutterError('Unable to load asset: $key');
    }
    return ByteData.sublistView(utf8.encode(text));
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    final String? text = _assetFor(key);
    if (text == null) {
      throw FlutterError('Unable to load asset: $key');
    }
    return text;
  }

  static String? _assetFor(String key) {
    if (key.endsWith('papers_index.json')) {
      return _indexJson;
    }
    if (key.endsWith('mock_2026_06_1.txt')) {
      return _paperText;
    }
    return null;
  }
}