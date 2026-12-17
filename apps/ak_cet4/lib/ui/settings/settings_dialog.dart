import 'dart:async';

import 'package:cet4_core/cet4_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/ak_cet4_controller.dart';
import '../../app/app_version.dart';
import '../../l10n/app_strings.dart';
import '../../theme/ak_cet4_theme.dart';

Future<void> showSettingsDialog(
  BuildContext context,
  AkCet4Controller controller,
) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return SettingsDialog(controller: controller);
    },
  );
}

class SettingsDialog extends StatelessWidget {
  const SettingsDialog({
    super.key,
    required this.controller,
  });

  static const List<double> _speedOptions = <double>[0.8, 1.0, 1.2, 1.5];

  final AkCet4Controller controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        final AkCet4Tokens tokens = AkCet4Tokens.of(context);
        final AppStrings s = controller.strings;
        final UserPreferences prefs = controller.prefs;
        final int scalePct = (prefs.fontScale * 100).round();

        return Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.settings_outlined,
                        size: 20,
                        color: tokens.accent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.settingsTitle,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: tokens.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: s.closeTooltip,
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _SectionLabel(
                    title: s.languageSectionTitle,
                    tokens: tokens,
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<AppLanguage>(
                    segments: <ButtonSegment<AppLanguage>>[
                      ButtonSegment<AppLanguage>(
                        value: AppLanguage.en,
                        label: Text(s.languageEnglish),
                      ),
                      ButtonSegment<AppLanguage>(
                        value: AppLanguage.zh,
                        label: Text(s.languageChinese),
                      ),
                    ],
                    selected: <AppLanguage>{prefs.language},
                    onSelectionChanged: (Set<AppLanguage> next) {
                      if (next.isNotEmpty) {
                        unawaited(controller.setLanguage(next.first));
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  _SectionLabel(
                    title: s.levelFieldLabel,
                    tokens: tokens,
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<ExamLevel>(
                    segments: <ButtonSegment<ExamLevel>>[
                      for (final ExamLevel level in ExamLevel.values)
                        ButtonSegment<ExamLevel>(
                          value: level,
                          label: Text(s.levelLabel(level)),
                        ),
                    ],
                    selected: <ExamLevel>{prefs.defaultExamLevel},
                    onSelectionChanged: (Set<ExamLevel> next) {
                      if (next.isNotEmpty) {
                        unawaited(controller.setDefaultExamLevel(next.first));
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 12),
                  _SectionLabel(
                    title: s.appearanceSectionTitle,
                    tokens: tokens,
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.darkModeLabel),
                    subtitle: Text(
                      s.darkModeSubtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: tokens.textSecondary,
                      ),
                    ),
                    value: prefs.darkMode,
                    onChanged: (bool value) =>
                        unawaited(controller.setDarkMode(value)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.fontScaleLabel,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: tokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      OutlinedButton(
                        onPressed: prefs.fontScale <= 0.76
                            ? null
                            : () => unawaited(
                                  controller.setFontScale(prefs.fontScale - 0.1),
                                ),
                        child: const Text('A-'),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.bgPage,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: tokens.borderHairline),
                        ),
                        child: Text(
                          '$scalePct%',
                          style: AkCet4Theme.tabularStyle(
                            TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: tokens.textPrimary,
                            ),
                          ),
                        ),
                      ),
                      OutlinedButton(
                        onPressed: prefs.fontScale >= 1.99
                            ? null
                            : () => unawaited(
                                  controller.setFontScale(prefs.fontScale + 0.1),
                                ),
                        child: const Text('A+'),
                      ),
                      TextButton(
                        onPressed: (prefs.fontScale - 1.0).abs() < 0.01
                            ? null
                            : () => unawaited(controller.setFontScale(1.0)),
                        child: Text(s.resetFontScaleLabel),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 12),
                  _SectionLabel(
                    title: s.practiceAudioSectionTitle,
                    tokens: tokens,
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.showTimerInPracticeTitle),
                    subtitle: Text(
                      s.showTimerInPracticeSubtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: tokens.textSecondary,
                      ),
                    ),
                    value: prefs.showTimerInPractice,
                    onChanged: (bool value) =>
                        unawaited(controller.setShowTimerInPractice(value)),
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.instantRevealTitle),
                    subtitle: Text(
                      s.instantRevealSubtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: tokens.textSecondary,
                      ),
                    ),
                    value: prefs.instantRevealInPractice,
                    onChanged: (bool value) =>
                        unawaited(controller.setInstantRevealInPractice(value)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.defaultPlaybackSpeedLabel,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: tokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final double speed in _speedOptions)
                        ChoiceChip(
                          label: Text(
                            '${speed.toStringAsFixed(1)}x',
                            style: AkCet4Theme.tabularStyle(const TextStyle()),
                          ),
                          selected:
                              (prefs.defaultPlaybackSpeed - speed).abs() < 0.05,
                          onSelected: (bool _) => unawaited(
                            controller.setDefaultPlaybackSpeed(speed),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          s.versionText(AppVersion.label),
                          style: AkCet4Theme.tabularStyle(
                            TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: tokens.textSecondary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(s.doneLabel),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({
    required this.title,
    required this.tokens,
  });

  final String title;
  final AkCet4Tokens tokens;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: tokens.textSecondary,
      ),
    );
  }
}
