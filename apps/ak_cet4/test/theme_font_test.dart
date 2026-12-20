import 'package:ak_cet4/theme/ak_cet4_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('light, dark, passage, and input styles all use PlusJakartaSans', () {
    for (final ThemeData theme in <ThemeData>[
      AkCetTheme.light(),
      AkCetTheme.dark(),
    ]) {
      expect(theme.textTheme.bodyLarge?.fontFamily, AkCetTheme.uiFontFamily);
      expect(theme.textTheme.bodyMedium?.fontFamily, AkCetTheme.uiFontFamily);
      expect(theme.textTheme.bodySmall?.fontFamily, AkCetTheme.uiFontFamily);
      expect(theme.textTheme.titleMedium?.fontFamily, AkCetTheme.uiFontFamily);
      expect(theme.textTheme.labelLarge?.fontFamily, AkCetTheme.uiFontFamily);
      expect(
        theme.inputDecorationTheme.hintStyle?.fontFamily,
        AkCetTheme.uiFontFamily,
      );
      expect(
        theme.inputDecorationTheme.labelStyle?.fontFamily,
        AkCetTheme.uiFontFamily,
      );
      expect(
        theme.textTheme.bodyLarge?.fontFamilyFallback,
        AkCetTheme.cjkFontFallback,
      );
    }

    final TextStyle passage = AkCetTheme.passageStyle(AkCetTokens.light);
    expect(AkCetTheme.passageFontFamily, AkCetTheme.uiFontFamily);
    expect(passage.fontFamily, AkCetTheme.uiFontFamily);
    expect(passage.fontFamilyFallback, AkCetTheme.cjkFontFallback);
    expect(AkCetTheme.cjkFontFallback.first, 'Microsoft YaHei');
  });
}
