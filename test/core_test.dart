import 'package:flutter_test/flutter_test.dart';
import 'package:henan_danzhao_app/core.dart';

Question makeQuestion({
  required String type,
  required String answer,
  List<String> accepted = const [],
  List<Map<String, String>> options = const [],
}) {
  return Question.fromMap({
    'id': 'TEST-1',
    'subject': '职测',
    'paper_id': 'TEST',
    'paper_name': '测试卷',
    'paper_order': 1,
    'type': type,
    'type_label': type,
    'stem': '测试题干',
    'material': null,
    'options_json': options.isEmpty ? '[]' : '[{"key":"A","text":"甲"},{"key":"B","text":"乙"}]',
    'answer': answer,
    'accepted_answers_json': accepted.isEmpty ? '[]' : '["${accepted.join('","')}"]',
    'explanation': '测试解析',
    'image_path': null,
    'image_paths_json': '[]',
    'chapter': '测试',
    'topic': '测试',
    'points': 1,
    'answer_type': 'key',
    'grading_mode': 'auto',
    'is_auto_gradable': 1,
    'is_original': 1,
    'supplement_note': null,
    'confidence': 'high',
    'note': null,
    'source': '测试',
    'year': 2024,
    'source_url': '',
  });
}

void main() {
  test('single choice grading', () {
    final q = makeQuestion(type: 'single', answer: 'B', options: [
      {'key': 'A', 'text': '甲'},
      {'key': 'B', 'text': '乙'},
    ]);
    expect(Grader.check(q, 'B'), isTrue);
    expect(Grader.check(q, 'b'), isTrue);
    expect(Grader.check(q, 'A'), isFalse);
  });

  test('fill grading ignores spaces and case', () {
    final q = makeQuestion(type: 'fill', answer: '15π 或 20π', accepted: ['15π', '20π', '15π 或 20π', '20π 或 15π']);
    expect(Grader.check(q, '15π'), isTrue);
    expect(Grader.check(q, ' 20π '), isTrue);
    expect(Grader.check(q, '20π 或 15π'), isTrue);
    expect(Grader.check(q, '15'), isFalse);
  });

  test('multiple choice no partial credit', () {
    final q = makeQuestion(type: 'multiple', answer: 'AC');
    expect(Grader.check(q, 'AC'), isTrue);
    expect(Grader.check(q, 'CA'), isTrue);
    expect(Grader.check(q, 'A'), isFalse);
    expect(Grader.check(q, 'ABC'), isFalse);
  });

  test('question parses options and accepted answers', () {
    final q = makeQuestion(type: 'fill', answer: 'x=1', accepted: ['x=1', 'x = 1']);
    expect(q.options, isEmpty);
    expect(q.acceptedAnswers, contains('x=1'));
    expect(q.isAutoGradable, isTrue);
    expect(q.isOriginal, isTrue);
  });
}
