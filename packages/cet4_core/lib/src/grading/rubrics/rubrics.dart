import '../../model/exam_profile.dart';
import 'cet4.dart';
import 'rubric.dart';

/// The rubric for an exam level, or null while its prose has not been written.
///
/// CET-6 gets its own rubric with its own listening types and word counts; it
/// must never borrow CET-4's prompt.
ExamRubric? rubricFor(ExamLevel level) => switch (level) {
      ExamLevel.cet4 => cet4Rubric,
      ExamLevel.cet6 => null,
    };
