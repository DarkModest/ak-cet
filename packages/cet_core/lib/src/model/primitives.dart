extension type const PaperId(String value) {}

extension type const QuestionNum(int value) {}

extension type const Millis(int value) {}

enum PaperFormat { modern, legacy }

sealed class ListeningSource {
  const ListeningSource();
}

final class StandardListening extends ListeningSource {
  const StandardListening(
    this.biliPage, {
    this.biliBvid = defaultBiliBvid,
  });

  static const String defaultBiliBvid = 'BV1oP411X7gX';

  final int? biliPage;
  final String biliBvid;
}

final class NoListening extends ListeningSource {
  const NoListening();
}

enum SectionKind { writing, listening, reading, translation }

enum ReadingSubType { cloze, match, careful }
