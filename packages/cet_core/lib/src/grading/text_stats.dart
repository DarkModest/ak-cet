abstract final class TextStats {
  static final RegExp _wordSplitRe = RegExp(r'[\s\n]+');

  /// Whitespace-separated word count, for the draft length the prompt reports.
  ///
  /// It is a fact about the draft, not an evaluation: nothing scores a draft
  /// from it.
  static int countWords(String text) {
    if (text.isEmpty) {
      return 0;
    }
    return text.split(_wordSplitRe).where((String w) => w.isNotEmpty).length;
  }
}