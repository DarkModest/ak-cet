import '../../model/exam_profile.dart';
import 'cet4.dart';
import 'cet6.dart';
import 'rubric.dart';

/// The rubric for an exam level, or null for a level without prose yet.
///
/// Each level gets its own rubric with its own listening types and word
/// counts; it must never borrow another level's prompt.
ExamRubric? rubricFor(ExamLevel level) => switch (level) {
      ExamLevel.cet4 => cet4Rubric,
      ExamLevel.cet6 => cet6Rubric,
    };
