import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/ak_cet4_theme.dart';

class OptionLetterBadge extends StatelessWidget {
  const OptionLetterBadge({
    super.key,
    required this.letter,
    required this.isSelected,
    required this.isEliminated,
    required this.tokens,
    this.size = 26,
    this.fontSize,
    this.idleBackgroundColor,
  });

  final String letter;
  final bool isSelected;
  final bool isEliminated;
  final AkCetTokens tokens;
  final double size;
  final double? fontSize;
  final Color? idleBackgroundColor;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color border;
    final double borderWidth;
    final Color fg;
    final TextDecoration? decoration;

    if (isSelected) {
      bg = tokens.accent;
      border = tokens.accent;
      borderWidth = 1.2;
      fg = Theme.of(context).colorScheme.onPrimary;
      decoration = null;
    } else if (isEliminated) {
      bg = tokens.bgPage;
      border = tokens.borderHairline;
      borderWidth = 1;
      fg = tokens.textMuted;
      decoration = TextDecoration.lineThrough;
    } else {
      bg = idleBackgroundColor ?? tokens.bgSurface;
      border = tokens.borderHairline;
      borderWidth = 1;
      fg = tokens.textPrimary;
      decoration = null;
    }

    final TextStyle baseStyle =
        Theme.of(context).textTheme.labelLarge ?? const TextStyle(fontSize: 13);

    return AnimatedScale(
      scale: isSelected ? 1.06 : 1.0,
      duration: AkCetMotion.of(context, AkCetMotion.fast),
      curve: AkCetMotion.curve,
      child: AnimatedContainer(
        duration: AkCetMotion.of(context, AkCetMotion.fast),
        curve: AkCetMotion.curve,
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: border, width: borderWidth),
        ),
        child: AnimatedDefaultTextStyle(
          duration: AkCetMotion.of(context, AkCetMotion.fast),
          curve: AkCetMotion.curve,
          style: baseStyle.copyWith(
            color: fg,
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            decoration: decoration,
            height: 1.0,
          ),
          child: Text(letter.trim().toUpperCase()),
        ),
      ),
    );
  }
}

class McqOptionRow extends StatelessWidget {
  const McqOptionRow({
    super.key,
    required this.letter,
    required this.text,
    required this.isSelected,
    required this.isEliminated,
    required this.fontScale,
    required this.tokens,
    required this.onTap,
    required this.onEliminate,
    this.textHeight,
  });

  final String letter;
  final String text;
  final bool isSelected;
  final bool isEliminated;
  final double fontScale;
  final AkCetTokens tokens;
  final VoidCallback onTap;
  final VoidCallback onEliminate;
  final double? textHeight;

  @override
  Widget build(BuildContext context) {
    final Color bg = isSelected
        ? tokens.accentTint
        : (isEliminated ? tokens.bgPage : tokens.bgSubtle);
    final Color border = isSelected ? tokens.accent : tokens.borderHairline;
    final Color fg = isSelected
        ? tokens.accent
        : (isEliminated ? tokens.textMuted : tokens.textPrimary);

    return Listener(
      onPointerDown: (PointerDownEvent event) {
        if (event.buttons == kSecondaryMouseButton) {
          onEliminate();
        }
      },
      child: AnimatedContainer(
        duration: AkCetMotion.of(context, AkCetMotion.fast),
        curve: AkCetMotion.curve,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: border, width: isSelected ? 1.5 : 1),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            onLongPress: onEliminate,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  OptionLetterBadge(
                    letter: letter,
                    isSelected: isSelected,
                    isEliminated: isEliminated,
                    tokens: tokens,
                    size: (24 * fontScale).clamp(22.0, 30.0),
                    fontSize: (13 * fontScale).clamp(12.0, 16.0),
                    idleBackgroundColor: tokens.bgSurface,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AnimatedDefaultTextStyle(
                      duration: AkCetMotion.of(context, AkCetMotion.fast),
                      curve: AkCetMotion.curve,
                      style: (Theme.of(context).textTheme.bodyMedium ??
                              const TextStyle())
                          .copyWith(
                        color: fg,
                        fontSize: 14 * fontScale,
                        height: textHeight,
                        decoration:
                            isEliminated ? TextDecoration.lineThrough : null,
                      ),
                      child: Text(text),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: onEliminate,
                    borderRadius: BorderRadius.circular(4),
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Icon(
                        Icons.close,
                        size: 16,
                        color:
                            isEliminated ? tokens.statusError : tokens.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
