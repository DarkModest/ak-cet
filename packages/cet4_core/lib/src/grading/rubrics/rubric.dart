import '../../model/report_scope.dart';

/// The level-specific prose one report prompt is assembled from.
///
/// Every string is the exam level's own wording: persona, grading scale note,
/// listening question types, and worked advice examples. The report builder
/// only chooses where each piece goes, so CET-4 and CET-6 prompts cannot drift
/// into each other's question types. A level with no rubric cannot build a
/// report prompt at all, which keeps a missing translation loud instead of
/// silently borrowing another level's text.
final class ExamRubric {
  const ExamRubric({
    required this.persona,
    required this.taskLead,
    required this.overviewRequirements,
    required this.writingRequirements,
    required this.listeningRequirements,
    required this.clozeRequirement,
    required this.matchRequirement,
    required this.carefulRequirement,
    required this.translationRequirements,
    required this.adviceClozeExample,
    required this.adviceListeningExample,
    required this.adviceWritingExample,
    required this.forecastRequirements,
    required this.practiceForecastRequirements,
    required this.practiceOverviewRequirements,
    required this.scoreScaleRule,
  });

  /// The assistant's identity paragraph.
  final String persona;

  /// The sentence introducing the four report parts.
  final String taskLead;

  final String overviewRequirements;
  final String writingRequirements;
  final String listeningRequirements;
  final String clozeRequirement;
  final String matchRequirement;
  final String carefulRequirement;
  final String translationRequirements;
  final String adviceClozeExample;
  final String adviceListeningExample;
  final String adviceWritingExample;
  final String forecastRequirements;
  final String practiceForecastRequirements;

  /// The practice-overview bullets, which name the sections in scope.
  final String Function(ReportScope scope) practiceOverviewRequirements;

  /// How the AI grade's 15-point scale is described in the grading contract.
  final String scoreScaleRule;
}