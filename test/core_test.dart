import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:henan_danzhao_app/core.dart';
import 'package:shared_preferences/shared_preferences.dart';

Question makeQuestion({
  required String type,
  required String answer,
  List<String> accepted = const [],
  List<Map<String, String>> options = const [],
  String id = 'TEST-1',
  int points = 1,
  String source = '测试',
}) {
  return Question.fromMap({
    'id': id,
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
    'points': points,
    'answer_type': 'key',
    'grading_mode': 'auto',
    'is_auto_gradable': 1,
    'is_original': 1,
    'supplement_note': null,
    'confidence': 'high',
    'note': null,
    'source': source,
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

  test('fill is auto, short is subjective and AI graded', () {
    final fill = makeQuestion(type: 'fill', answer: '1/2');
    final short = makeQuestion(type: 'short', answer: '参考答案');
    expect(fill.isAiSubjective, isFalse);
    expect(short.isAiSubjective, isTrue);
  });

  test('AI grade result parses string numbers and clamps score', () {
    final g = AiGradeResult.fromJson({
      'score': '3',
      'max_score': '5',
      'hit_points': ['要点1'],
      'missed_points': ['要点2'],
      'issues': '有漏点',
      'improvement': '补充要点2',
    });
    expect(g.score, 3.0);
    expect(g.maxScore, 5.0);
    expect(g.hitPoints, ['要点1']);
    expect(g.improvement, '补充要点2');
  });

  test('paper result waits for AI and adds subjective score', () {
    const paper = Paper(
      id: 'PAPER-TEST',
      subject: '职测',
      name: '测试卷',
      school: '',
      year: 2026,
      officialQuestionCount: 2,
      includedQuestionCount: 2,
      officialTotalScore: 10,
      includedTotalScore: 10,
      isComplete: true,
      supplementCount: 0,
      originalCount: 2,
      hasSupplements: false,
      sourceUrl: '',
      notes: '',
      sortOrder: 0,
    );
    final single = makeQuestion(
      id: 'Q1',
      type: 'single',
      answer: 'B',
      points: 6,
      options: [
        {'key': 'A', 'text': '甲'},
        {'key': 'B', 'text': '乙'},
      ],
    );
    final short = makeQuestion(id: 'Q2', type: 'short', answer: '参考要点', points: 4);
    var result = PaperResult(
      paper: paper,
      sessionId: 1,
      questions: [single, short],
      answers: {'Q1': 'B', 'Q2': '我的答案'},
    );
    expect(result.objectiveScore, 6);
    expect(result.subjectiveScore, 0);
    expect(result.pendingCount, 1);
    expect(result.wrongQuestions, isEmpty);

    result = PaperResult(
      paper: paper,
      sessionId: 1,
      questions: [single, short],
      answers: {'Q1': 'B', 'Q2': '我的答案'},
      aiGrades: {
        'Q2': const AiGradeResult(
          score: 2,
          maxScore: 4,
          hitPoints: ['要点一'],
          missedPoints: ['要点二'],
          issues: '漏点',
          improvement: '补充',
        ),
      },
    );
    expect(result.score, 8);
    expect(result.pendingCount, 0);
    expect(result.wrongQuestions.map((q) => q.id), contains('Q2'));
  });

  test('question bank_visible JSON values are booleans', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final raw = await rootBundle.loadString('assets/data/questions.json');
    final list = (jsonDecode(raw) as Map<String, dynamic>)['questions'] as List;
    expect(list.length, 3412);
    expect(list.every((q) => q['bank_visible'] is bool), isTrue);
  });

  test('AI prompts have defaults and can be saved/reset', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final app = AppState();
    await app.load();
    expect(app.promptFor('explain'), defaultAiPrompts['explain']);
    await app.setAiPrompt('explain', '自定义讲解要求');
    expect(app.promptFor('explain'), '自定义讲解要求');
    final reloaded = AppState();
    await reloaded.load();
    expect(reloaded.promptFor('explain'), '自定义讲解要求');
    await reloaded.resetAiPrompt('explain');
    expect(reloaded.promptFor('explain'), defaultAiPrompts['explain']);
  });

  test('AI generated question is marked separately', () {
    final q = makeQuestion(type: 'single', answer: 'A', source: 'AI 出题');
    expect(q.isAiGenerated, isTrue);
    expect(q.isOriginal, isTrue); // makeQuestion 默认字段，仅验证来源识别
  });
}
