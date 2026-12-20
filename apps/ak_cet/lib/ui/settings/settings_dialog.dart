import 'dart:async';

import 'package:cet_core/cet_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../adapters/ai/ai_grader_port.dart';
import '../../app/ak_cet_controller.dart';
import '../../app/app_version.dart';
import '../../l10n/app_strings.dart';
import '../../theme/ak_cet_theme.dart';

Future<void> showSettingsDialog(
  BuildContext context,
  AkCetController controller,
) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return SettingsDialog(controller: controller);
    },
  );
}

class SettingsDialog extends StatefulWidget {
  const SettingsDialog({
    super.key,
    required this.controller,
  });

  static const List<double> _speedOptions = <double>[0.8, 1.0, 1.2, 1.5];

  final AkCetController controller;

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  late final TextEditingController _baseUrlController;
  late final TextEditingController _apiKeyController;
  late final TextEditingController _modelController;
  bool _showApiKey = false;
  bool _aiSectionExpanded = false;
  bool _testingConnection = false;
  String? _connectionStatus;
  bool _connectionOk = false;

  @override
  void initState() {
    super.initState();
    final UserPreferences prefs = widget.controller.prefs;
    _baseUrlController = TextEditingController(text: prefs.aiBaseUrl);
    _apiKeyController = TextEditingController(text: prefs.aiApiKey);
    _modelController = TextEditingController(text: prefs.aiModel);
  }

  @override
  void dispose() {
    _baseUrlController.dispose();
    _apiKeyController.dispose();
    _modelController.dispose();
    super.dispose();
  }

  void _saveAiConfig() {
    unawaited(
      widget.controller.setAiProviderConfig(
        baseUrl: _baseUrlController.text,
        apiKey: _apiKeyController.text,
        model: _modelController.text,
      ),
    );
    if (_connectionStatus != null) {
      setState(() {
        _connectionStatus = null;
        _connectionOk = false;
      });
    }
  }

  Future<void> _clearAiConfig() async {
    _baseUrlController.clear();
    _apiKeyController.clear();
    _modelController.clear();
    setState(() {
      _connectionStatus = null;
      _connectionOk = false;
      _showApiKey = false;
    });
    await widget.controller.clearAiProviderConfig();
  }

  Future<void> _testConnection(AppStrings s) async {
    final String baseUrl = _baseUrlController.text.trim();
    final String apiKey = _apiKeyController.text.trim();
    final String model = _modelController.text.trim();
    await widget.controller.setAiProviderConfig(
      baseUrl: baseUrl,
      apiKey: apiKey,
      model: model,
    );
    setState(() {
      _testingConnection = true;
      _connectionStatus = null;
      _connectionOk = false;
    });
    final AiGradeRequestResult result =
        await widget.controller.testAiProviderConnection(
      baseUrl: baseUrl,
      apiKey: apiKey,
      model: model,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _testingConnection = false;
      switch (result) {
        case AiGradeRequestSuccess(:final int statusCode, :final int elapsedMs):
          _connectionOk = true;
          _connectionStatus = s.aiConnectionOk(statusCode, elapsedMs);
        case AiGradeRequestFailure(
          :final String message,
          :final AiGradeRequestErrorKind kind,
        ):
          _connectionOk = false;
          _connectionStatus = s.aiRequestError(kind.name, message);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AkCetController controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        final AkCetTokens tokens = AkCetTokens.of(context);
        final AppStrings s = controller.strings;
        final UserPreferences prefs = controller.prefs;
        final int scalePct = (prefs.fontScale * 100).round();
        final bool hasAnyAiInput =
            _baseUrlController.text.trim().isNotEmpty ||
            _apiKeyController.text.trim().isNotEmpty ||
            _modelController.text.trim().isNotEmpty;

        return Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                  child: Row(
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
                ),
                const Divider(height: 1),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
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
                          style: AkCetTheme.tabularStyle(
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
                      for (final double speed in SettingsDialog._speedOptions)
                        ChoiceChip(
                          label: Text(
                            '${speed.toStringAsFixed(1)}x',
                            style: AkCetTheme.tabularStyle(const TextStyle()),
                          ),
                          selected:
                              (prefs.defaultPlaybackSpeed - speed).abs() < 0.05,
                          onSelected: (bool _) => unawaited(
                            controller.setDefaultPlaybackSpeed(speed),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 12),
                  InkWell(
                    key: const Key('aiProviderHeaderToggle'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => setState(
                      () => _aiSectionExpanded = !_aiSectionExpanded,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: _SectionLabel(
                              title: s.aiProviderSectionTitle,
                              tokens: tokens,
                            ),
                          ),
                          if (prefs.hasCustomAiProvider) ...<Widget>[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: tokens.statusPassBg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                s.aiProviderConfiguredBadge,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: tokens.statusPass,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Icon(
                            _aiSectionExpanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 20,
                            color: tokens.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  AnimatedSize(
                    duration: AkCetMotion.of(context, AkCetMotion.normal),
                    curve: AkCetMotion.curve,
                    alignment: Alignment.topCenter,
                    child: _aiSectionExpanded
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              const SizedBox(height: 6),
                              Text(
                                s.aiProviderDesc,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: tokens.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              _FieldLabel(
                                text: s.aiBaseUrlLabel,
                                tokens: tokens,
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                key: const Key('aiBaseUrlField'),
                                controller: _baseUrlController,
                                keyboardType: TextInputType.url,
                                autocorrect: false,
                                enableSuggestions: false,
                                onChanged: (_) => _saveAiConfig(),
                                decoration: const InputDecoration(
                                  hintText: 'https://api.example.com/v1',
                                  isDense: true,
                                ),
                              ),
                              const SizedBox(height: 10),
                              _FieldLabel(text: s.aiApiKeyLabel, tokens: tokens),
                              const SizedBox(height: 6),
                              TextField(
                                key: const Key('aiApiKeyField'),
                                controller: _apiKeyController,
                                obscureText: !_showApiKey,
                                autocorrect: false,
                                enableSuggestions: false,
                                onChanged: (_) => _saveAiConfig(),
                                decoration: InputDecoration(
                                  hintText: 'sk-...',
                                  isDense: true,
                                  suffixIcon: TextButton(
                                    onPressed: () => setState(
                                      () => _showApiKey = !_showApiKey,
                                    ),
                                    child: Text(
                                      _showApiKey
                                          ? s.hideSecretLabel
                                          : s.showSecretLabel,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              _FieldLabel(text: s.aiModelLabel, tokens: tokens),
                              const SizedBox(height: 6),
                              TextField(
                                key: const Key('aiModelField'),
                                controller: _modelController,
                                autocorrect: false,
                                enableSuggestions: false,
                                onChanged: (_) => _saveAiConfig(),
                                decoration: InputDecoration(
                                  hintText: s.aiModelPlaceholder,
                                  isDense: true,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: tokens.bgPage,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: tokens.borderHairline,
                                  ),
                                ),
                                child: Text(
                                  s.aiProviderHint,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: tokens.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: <Widget>[
                                  OutlinedButton(
                                    key: const Key('aiTestConnectionButton'),
                                    onPressed: _testingConnection
                                        ? null
                                        : () => unawaited(_testConnection(s)),
                                    child: _testingConnection
                                        ? Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: <Widget>[
                                              const SizedBox(
                                                width: 14,
                                                height: 14,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(s.testingConnectionLabel),
                                            ],
                                          )
                                        : Text(s.testConnectionLabel),
                                  ),
                                  OutlinedButton(
                                    key: const Key('aiClearConfigButton'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: tokens.statusError,
                                    ),
                                    onPressed:
                                        hasAnyAiInput && !_testingConnection
                                            ? () => unawaited(_clearAiConfig())
                                            : null,
                                    child: Text(s.clearProviderLabel),
                                  ),
                                  if (_connectionStatus
                                      case final String status)
                                    Text(
                                      status,
                                      style: AkCetTheme.tabularStyle(
                                        TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: _connectionOk
                                              ? tokens.statusPass
                                              : tokens.statusError,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          )
                        : const SizedBox.shrink(),
                  ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          s.versionText(AppVersion.label),
                          style: AkCetTheme.tabularStyle(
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
                ),
              ],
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
  final AkCetTokens tokens;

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

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({
    required this.text,
    required this.tokens,
  });

  final String text;
  final AkCetTokens tokens;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: tokens.textPrimary,
      ),
    );
  }
}
