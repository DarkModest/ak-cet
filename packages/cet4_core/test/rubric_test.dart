import 'package:cet4_core/cet4_core.dart';
import 'package:test/test.dart';

void main() {
  test('every level has its own rubric, never a borrowed one', () {
    final ExamRubric cet4 = rubricFor(ExamLevel.cet4)!;
    final ExamRubric cet6 = rubricFor(ExamLevel.cet6)!;

    expect(identical(cet4, cet6), isFalse);
    expect(cet4.persona, isNot(equals(cet6.persona)));
    expect(cet4.persona, contains('四级'));
    expect(cet6.persona, contains('六级'));
    expect(cet6.listeningRequirements, contains('讲座'));
    expect(cet4.listeningRequirements, contains('短文'));
  });
}
