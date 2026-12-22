import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

// ---------------------------------------------------------------------------
// 设置
// ---------------------------------------------------------------------------
class AppState extends ChangeNotifier {
  bool darkMode = false;
  bool shuffleOptions = false;
  String aiBaseUrl = '';
  String aiApiKey = '';
  String aiModel = '';
  SharedPreferences? _prefs;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    darkMode = _prefs?.getBool('darkMode') ?? false;
    shuffleOptions = _prefs?.getBool('shuffleOptions') ?? false;
    aiBaseUrl = _prefs?.getString('aiBaseUrl') ?? '';
    aiApiKey = _prefs?.getString('aiApiKey') ?? '';
    aiModel = _prefs?.getString('aiModel') ?? '';
    aiBaseUrl = aiBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    // 兼容旧版本误填的模型名 “deepseek”，DeepSeek 官方接口支持的是 deepseek-flash / deepseek-v4-pro。
    if (aiModel == 'deepseek' && aiBaseUrl.contains('deepseek')) {
      aiModel = 'deepseek-flash';
      await _prefs?.setString('aiModel', aiModel);
    }
  }

  Future<void> setDarkMode(bool v) async {
    darkMode = v;
    notifyListeners();
    await _prefs?.setBool('darkMode', v);
  }

  Future<void> setShuffleOptions(bool v) async {
    shuffleOptions = v;
    notifyListeners();
    await _prefs?.setBool('shuffleOptions', v);
  }

  Future<void> setAiConfig(String baseUrl, String apiKey, String model) async {
    aiBaseUrl = baseUrl.trim();
    aiApiKey = apiKey.trim();
    aiModel = model.trim();
    notifyListeners();
    await _prefs?.setString('aiBaseUrl', aiBaseUrl);
    await _prefs?.setString('aiApiKey', aiApiKey);
    await _prefs?.setString('aiModel', aiModel);
  }

  bool get aiConfigured =>
      aiBaseUrl.trim().isNotEmpty && aiApiKey.trim().isNotEmpty && aiModel.trim().isNotEmpty;
}

// ---------------------------------------------------------------------------
// 模型
// ---------------------------------------------------------------------------
class QuestionOption {
  final String key;
  final String text;
  const QuestionOption({required this.key, required this.text});
}

class Question {
  final String id;
  final String subject;
  final String paperId;
  final String paperName;
  final int paperOrder;
  final String type;
  final String typeLabel;
  final String stem;
  final String? material;
  final List<QuestionOption> options;
  final String answer;
  final List<String> acceptedAnswers;
  final String explanation;
  final String? imagePath;
  final List<String> imagePaths;
  final String chapter;
  final String topic;
  final int points;
  final String answerType;
  final String gradingMode;
  final bool isAutoGradable;
  final bool isOriginal;
  final bool bankVisible;
  final String? supplementNote;
  final String confidence;
  final String? note;
  final String source;
  final int year;
  final String sourceUrl;

  const Question({
    required this.id,
    required this.subject,
    required this.paperId,
    required this.paperName,
    required this.paperOrder,
    required this.type,
    required this.typeLabel,
    required this.stem,
    this.material,
    required this.options,
    required this.answer,
    required this.acceptedAnswers,
    required this.explanation,
    this.imagePath,
    required this.imagePaths,
    required this.chapter,
    required this.topic,
    required this.points,
    required this.answerType,
    required this.gradingMode,
    required this.isAutoGradable,
    required this.isOriginal,
    this.bankVisible = true,
    this.supplementNote,
    required this.confidence,
    this.note,
    required this.source,
    required this.year,
    required this.sourceUrl,
  });

  bool get isSubjective => type == 'short' || type == 'solve' || type == 'essay';
  bool get isAiSubjective =>
      options.isEmpty &&
      (isSubjective || gradingMode == 'ai' || answerType == 'reference' || !isAutoGradable);
  bool get isMultiple => type == 'multiple';
  bool get isChoice => type == 'single' || type == 'multiple' || type == 'judge';

  factory Question.fromMap(Map<String, Object?> m) {
    final options = <QuestionOption>[];
    final rawOptions = m['options_json'];
    if (rawOptions is String && rawOptions.isNotEmpty) {
      final list = jsonDecode(rawOptions) as List;
      for (final e in list) {
        final map = Map<String, dynamic>.from(e as Map);
        options.add(QuestionOption(key: map['key'].toString(), text: map['text'].toString()));
      }
    }
    List<String> strings(dynamic v) {
      if (v is! String || v.isEmpty) return [];
      return (jsonDecode(v) as List).map((e) => e.toString()).toList();
    }

    return Question(
      id: m['id'] as String,
      subject: (m['subject'] ?? '') as String,
      paperId: (m['paper_id'] ?? '') as String,
      paperName: (m['paper_name'] ?? '') as String,
      paperOrder: (m['paper_order'] as num?)?.toInt() ?? 0,
      type: (m['type'] ?? 'single') as String,
      typeLabel: (m['type_label'] ?? '') as String,
      stem: (m['stem'] ?? '') as String,
      material: m['material'] as String?,
      options: options,
      answer: (m['answer'] ?? '') as String,
      acceptedAnswers: strings(m['accepted_answers_json']),
      explanation: (m['explanation'] ?? '') as String,
      imagePath: m['image_path'] as String?,
      imagePaths: strings(m['image_paths_json']),
      chapter: (m['chapter'] ?? '') as String,
      topic: (m['topic'] ?? '') as String,
      points: (m['points'] as num?)?.toInt() ?? 0,
      answerType: (m['answer_type'] ?? 'key') as String,
      gradingMode: (m['grading_mode'] ?? 'auto') as String,
      isAutoGradable: ((m['is_auto_gradable'] as num?)?.toInt() ?? 0) == 1,
      isOriginal: ((m['is_original'] as num?)?.toInt() ?? 1) == 1,
      bankVisible: ((m['bank_visible'] as num?)?.toInt() ?? 1) == 1,
      supplementNote: m['supplement_note'] as String?,
      confidence: (m['confidence'] ?? 'high') as String,
      note: m['note'] as String?,
      source: (m['source'] ?? '') as String,
      year: (m['year'] as num?)?.toInt() ?? 0,
      sourceUrl: (m['source_url'] ?? '') as String,
    );
  }
}

class Paper {
  final String id;
  final String subject;
  final String name;
  final String school;
  final int year;
  final String? paperGroupId;
  final int officialQuestionCount;
  final int includedQuestionCount;
  final int officialTotalScore;
  final int includedTotalScore;
  final int? durationMinutes;
  final int? groupDurationMinutes;
  final bool isComplete;
  final int supplementCount;
  final int originalCount;
  final bool hasSupplements;
  final String sourceUrl;
  final String notes;
  final int sortOrder;

  const Paper({
    required this.id,
    required this.subject,
    required this.name,
    required this.school,
    required this.year,
    this.paperGroupId,
    required this.officialQuestionCount,
    required this.includedQuestionCount,
    required this.officialTotalScore,
    required this.includedTotalScore,
    this.durationMinutes,
    this.groupDurationMinutes,
    required this.isComplete,
    required this.supplementCount,
    required this.originalCount,
    required this.hasSupplements,
    required this.sourceUrl,
    required this.notes,
    required this.sortOrder,
  });

  factory Paper.fromMap(Map<String, Object?> m) => Paper(
        id: m['id'] as String,
        subject: (m['subject'] ?? '') as String,
        name: (m['name'] ?? '') as String,
        school: (m['school'] ?? '') as String,
        year: (m['year'] as num?)?.toInt() ?? 0,
        paperGroupId: m['paper_group_id'] as String?,
        officialQuestionCount: (m['official_question_count'] as num?)?.toInt() ?? 0,
        includedQuestionCount: (m['included_question_count'] as num?)?.toInt() ?? 0,
        officialTotalScore: (m['official_total_score'] as num?)?.toInt() ?? 0,
        includedTotalScore: (m['included_total_score'] as num?)?.toInt() ?? 0,
        durationMinutes: (m['duration_minutes'] as num?)?.toInt(),
        groupDurationMinutes: (m['group_duration_minutes'] as num?)?.toInt(),
        isComplete: ((m['is_complete'] as num?)?.toInt() ?? 0) == 1,
        supplementCount: (m['supplement_count'] as num?)?.toInt() ?? 0,
        originalCount: (m['original_count'] as num?)?.toInt() ?? 0,
        hasSupplements: ((m['has_supplements'] as num?)?.toInt() ?? 0) == 1,
        sourceUrl: (m['source_url'] ?? '') as String,
        notes: (m['notes'] ?? '') as String,
        sortOrder: (m['sort_order'] as num?)?.toInt() ?? 0,
      );
}

// ---------------------------------------------------------------------------
// 数据库
// ---------------------------------------------------------------------------
class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    final path = p.join(dir, 'henan_danzhao.db');
    _db = await openDatabase(
      path,
      version: 3,
      onCreate: (db, version) async {
        await _createTables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // 只新增表，不删除/重建用户数据。
        await _createTables(db);
        if (oldVersion < 3) {
          final cols = await db.rawQuery('PRAGMA table_info(questions)');
          if (!cols.any((c) => c['name'] == 'bank_visible')) {
            await db.execute('ALTER TABLE questions ADD COLUMN bank_visible INTEGER NOT NULL DEFAULT 1');
          }
        }
      },
    );
    await _seedIfNeeded(_db!);
    return _db!;
  }

  Future<void> _createTables(Database db) async {
    final sql = <String>[
      '''CREATE TABLE IF NOT EXISTS subjects (
        id TEXT PRIMARY KEY, name TEXT NOT NULL, sort_order INTEGER NOT NULL
      )''',
      '''CREATE TABLE IF NOT EXISTS papers (
        id TEXT PRIMARY KEY, subject TEXT NOT NULL, name TEXT NOT NULL, school TEXT,
        year INTEGER, paper_group_id TEXT,
        official_question_count INTEGER, included_question_count INTEGER,
        official_total_score INTEGER, included_total_score INTEGER,
        duration_minutes INTEGER, group_duration_minutes INTEGER,
        is_complete INTEGER NOT NULL DEFAULT 0,
        supplement_count INTEGER NOT NULL DEFAULT 0,
        original_count INTEGER NOT NULL DEFAULT 0,
        has_supplements INTEGER NOT NULL DEFAULT 0,
        source_url TEXT, notes TEXT, sort_order INTEGER
      )''',
      '''CREATE TABLE IF NOT EXISTS questions (
        id TEXT PRIMARY KEY, subject TEXT NOT NULL, paper_id TEXT NOT NULL,
        paper_name TEXT NOT NULL, paper_order INTEGER NOT NULL,
        type TEXT NOT NULL, type_label TEXT, stem TEXT NOT NULL, material TEXT,
        options_json TEXT NOT NULL, answer TEXT NOT NULL, accepted_answers_json TEXT,
        explanation TEXT, image_path TEXT, image_paths_json TEXT,
        chapter TEXT, topic TEXT, points INTEGER NOT NULL DEFAULT 0,
        answer_type TEXT, grading_mode TEXT,
        is_auto_gradable INTEGER NOT NULL DEFAULT 0,
        is_original INTEGER NOT NULL DEFAULT 1,
        supplement_note TEXT, confidence TEXT, note TEXT, source TEXT,
        year INTEGER, source_url TEXT, content_hash TEXT,
        bank_visible INTEGER NOT NULL DEFAULT 1
      )''',
      '''CREATE TABLE IF NOT EXISTS user_question_state (
        question_id TEXT PRIMARY KEY, subject TEXT NOT NULL,
        seen_count INTEGER NOT NULL DEFAULT 0,
        correct_count INTEGER NOT NULL DEFAULT 0,
        wrong_count INTEGER NOT NULL DEFAULT 0,
        is_favorite INTEGER NOT NULL DEFAULT 0,
        is_wrong_active INTEGER NOT NULL DEFAULT 0,
        last_answer TEXT, last_answered_at TEXT,
        last_review_at TEXT, next_review_at TEXT,
        interval_index INTEGER NOT NULL DEFAULT -1,
        correct_streak INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT
      )''',
      '''CREATE TABLE IF NOT EXISTS answer_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        question_id TEXT NOT NULL, mode TEXT NOT NULL, paper_id TEXT,
        user_answer TEXT, is_correct INTEGER, answered_at TEXT, duration_ms INTEGER
      )''',
      '''CREATE TABLE IF NOT EXISTS paper_sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT, paper_id TEXT NOT NULL,
        started_at TEXT, updated_at TEXT, finished_at TEXT,
        current_index INTEGER NOT NULL DEFAULT 0,
        answers_json TEXT, marked_json TEXT,
        status TEXT NOT NULL DEFAULT 'doing',
        score INTEGER, correct_count INTEGER, total_count INTEGER
      )''',
      '''CREATE TABLE IF NOT EXISTS paper_ai_grades (
        session_id INTEGER NOT NULL, question_id TEXT NOT NULL,
        result_json TEXT, score REAL NOT NULL DEFAULT 0, max_score REAL NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'graded', error TEXT, user_answer TEXT, updated_at TEXT,
        PRIMARY KEY (session_id, question_id)
      )''',
      '''CREATE TABLE IF NOT EXISTS scratch_notes (
        question_id TEXT PRIMARY KEY, strokes_json TEXT NOT NULL, updated_at TEXT
      )''',
      'CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT)',
      'CREATE TABLE IF NOT EXISTS app_meta (key TEXT PRIMARY KEY, value TEXT)',
      'CREATE INDEX IF NOT EXISTS idx_questions_subject ON questions(subject)',
      'CREATE INDEX IF NOT EXISTS idx_questions_paper ON questions(paper_id, paper_order)',
      'CREATE INDEX IF NOT EXISTS idx_questions_type ON questions(type)',
      'CREATE INDEX IF NOT EXISTS idx_questions_chapter ON questions(chapter, topic)',
      'CREATE INDEX IF NOT EXISTS idx_uqs_next_review ON user_question_state(next_review_at)',
      'CREATE INDEX IF NOT EXISTS idx_uqs_wrong ON user_question_state(is_wrong_active)',
      'CREATE INDEX IF NOT EXISTS idx_uqs_favorite ON user_question_state(is_favorite)',
      'CREATE INDEX IF NOT EXISTS idx_logs_question ON answer_logs(question_id)',
      'CREATE INDEX IF NOT EXISTS idx_sessions_paper ON paper_sessions(paper_id, status)',
    ];
    for (final s in sql) {
      await db.execute(s);
    }
  }

  Future<void> _seedIfNeeded(Database db) async {
    final rows = await db.query('app_meta', where: 'key = ?', whereArgs: ['seed_version']);
    final ver = rows.isEmpty ? null : rows.first['value'];
    if (ver == '3') return;
    await _seed(db);
  }

  Future<void> _seed(Database db) async {
    final subjectsJson = jsonDecode(await rootBundle.loadString('assets/data/subjects.json')) as Map<String, dynamic>;
    final papersJson = jsonDecode(await rootBundle.loadString('assets/data/papers.json')) as Map<String, dynamic>;
    final questionsJson = jsonDecode(await rootBundle.loadString('assets/data/questions.json')) as Map<String, dynamic>;
    final subjects = subjectsJson['subjects'] as List;
    final papers = papersJson['papers'] as List;
    final questions = questionsJson['questions'] as List;

    await db.transaction((txn) async {
      await txn.delete('questions');
      await txn.delete('papers');
      await txn.delete('subjects');
      final batch = txn.batch();
      for (final s in subjects) {
        final m = Map<String, dynamic>.from(s as Map);
        batch.insert('subjects', {
          'id': m['id'],
          'name': m['name'],
          'sort_order': m['sort_order'],
        });
      }
      for (final pItem in papers) {
        final m = Map<String, dynamic>.from(pItem as Map);
        batch.insert('papers', {
          'id': m['id'],
          'subject': m['subject'],
          'name': m['name'],
          'school': m['school'],
          'year': m['year'],
          'paper_group_id': m['paper_group_id'],
          'official_question_count': m['official_question_count'],
          'included_question_count': m['included_question_count'],
          'official_total_score': m['official_total_score'],
          'included_total_score': m['included_total_score'],
          'duration_minutes': m['duration_minutes'],
          'group_duration_minutes': m['group_duration_minutes'],
          'is_complete': m['is_complete'] == true ? 1 : 0,
          'supplement_count': m['supplement_count'] ?? 0,
          'original_count': m['original_count'] ?? 0,
          'has_supplements': m['has_supplements'] == true ? 1 : 0,
          'source_url': m['source_url'],
          'notes': m['notes'],
          'sort_order': m['sort_order'],
        });
      }
      for (final qItem in questions) {
        final m = Map<String, dynamic>.from(qItem as Map);
        batch.insert('questions', {
          'id': m['id'],
          'subject': m['subject'],
          'paper_id': m['paper_id'],
          'paper_name': m['paper_name'],
          'paper_order': m['paper_order'],
          'type': m['type'],
          'type_label': m['type_label'],
          'stem': m['stem'],
          'material': m['material'],
          'options_json': jsonEncode(m['options'] ?? []),
          'answer': m['answer'],
          'accepted_answers_json': jsonEncode(m['accepted_answers'] ?? []),
          'explanation': m['explanation'],
          'image_path': m['image_path'],
          'image_paths_json': jsonEncode(m['image_paths'] ?? []),
          'chapter': m['chapter'],
          'topic': m['topic'],
          'points': m['points'],
          'answer_type': m['answer_type'],
          'grading_mode': m['grading_mode'],
          'is_auto_gradable': m['is_auto_gradable'] == true ? 1 : 0,
          'is_original': m['is_original'] == true ? 1 : 0,
          'supplement_note': m['supplement_note'],
          'confidence': m['confidence'],
          'note': m['note'],
          'source': m['source'],
          'year': m['year'],
          'source_url': m['source_url'],
          'content_hash': m['content_hash'],
          'bank_visible': m['bank_visible'] == true ? 1 : 0,
        });
      }
      await batch.commit(noResult: true);
      await txn.insert('app_meta', {'key': 'seed_version', 'value': '3'},
          conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }
}

// ---------------------------------------------------------------------------
// 判分
// ---------------------------------------------------------------------------
class Grader {
  static String normalizeFill(String s) {
    return s
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), '')
        .replaceAll('，', ',')
        .replaceAll('（', '(')
        .replaceAll('）', ')')
        .replaceAll('－', '-')
        .replaceAll('−', '-');
  }

  static String normalizeLetters(String s) {
    final letters = s.toUpperCase().replaceAll(RegExp(r'[^A-Z]'), '').split('')..sort();
    return letters.join();
  }

  static bool check(Question q, String userAnswer) {
    switch (q.type) {
      case 'single':
        return userAnswer.trim().toUpperCase() == q.answer.trim().toUpperCase();
      case 'multiple':
        return normalizeLetters(userAnswer) == normalizeLetters(q.answer);
      case 'judge':
        return userAnswer.trim() == q.answer.trim();
      case 'fill':
        final u = normalizeFill(userAnswer);
        final list = q.acceptedAnswers.isEmpty ? [q.answer] : q.acceptedAnswers;
        return list.any((a) => normalizeFill(a) == u);
      default:
        return false;
    }
  }
}

// ---------------------------------------------------------------------------
// AI
// ---------------------------------------------------------------------------
class AiNotConfiguredException implements Exception {
  @override
  String toString() => 'AI 未配置';
}

class AiGrade {
  final bool correct;
  final String feedback;
  const AiGrade({required this.correct, required this.feedback});
}

class AiGradeResult {
  final double score;
  final double maxScore;
  final List<String> hitPoints;
  final List<String> missedPoints;
  final String issues;
  final String improvement;

  const AiGradeResult({
    required this.score,
    required this.maxScore,
    required this.hitPoints,
    required this.missedPoints,
    required this.issues,
    required this.improvement,
  });

  Map<String, dynamic> toJson() => {
        'score': score,
        'max_score': maxScore,
        'hit_points': hitPoints,
        'missed_points': missedPoints,
        'issues': issues,
        'improvement': improvement,
      };

  factory AiGradeResult.fromJson(Map<String, dynamic> m) {
    List<String> strings(dynamic v) {
      if (v is List) return v.map((e) => e.toString()).toList();
      if (v == null) return [];
      return [v.toString()];
    }

    double number(dynamic v) => v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? 0;
    final maxScore = number(m['max_score']);
    var score = number(m['score']);
    if (maxScore > 0) score = score.clamp(0, maxScore).toDouble();
    return AiGradeResult(
      score: score,
      maxScore: maxScore,
      hitPoints: strings(m['hit_points']),
      missedPoints: strings(m['missed_points']),
      issues: (m['issues'] ?? '').toString(),
      improvement: (m['improvement'] ?? '').toString(),
    );
  }
}

class AiService {
  final AppState app;
  AiService(this.app);

  Uri get _uri {
    var base = app.aiBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (base.endsWith('/chat/completions')) {
      return Uri.parse(base);
    }
    return Uri.parse('$base/chat/completions');
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${app.aiApiKey.trim()}',
      };

  String _optionsText(Question q) {
    return q.options.map((o) => '${o.key}. ${o.text}').join('\n');
  }

  String _questionText(Question q) {
    final buffer = StringBuffer();
    buffer.writeln('科目：${q.subject}');
    buffer.writeln('题型：${q.typeLabel}');
    if (q.material != null && q.material!.isNotEmpty) {
      buffer.writeln('材料：${q.material}');
    }
    buffer.writeln('题干：${q.stem}');
    if (q.options.isNotEmpty) buffer.writeln('选项：\n${_optionsText(q)}');
    buffer.writeln('正确答案/参考答案：${q.answer}');
    buffer.writeln('现有解析：${q.explanation}');
    return buffer.toString();
  }

  Stream<String> explain(Question q) async* {
    if (!app.aiConfigured) throw AiNotConfiguredException();
    final client = http.Client();
    try {
      final body = jsonEncode({
        'model': app.aiModel.trim(),
        'stream': true,
        'temperature': 0.4,
        'messages': [
          {
            'role': 'system',
            'content': '你是河南单招考试辅导老师。请用简洁易懂的中文讲解题目：先给出答案，再解释为什么，指出易错点。不要编造题目信息。',
          },
          {'role': 'user', 'content': _questionText(q)},
        ],
      });
      final req = http.Request('POST', _uri)
        ..headers.addAll(_headers)
        ..body = body;
      final resp = await client.send(req).timeout(const Duration(seconds: 90));
      if (resp.statusCode != 200) {
        final text = await resp.stream.bytesToString();
        throw Exception('AI 请求失败（${resp.statusCode}）：${text.substring(0, min(text.length, 300))}');
      }
      final contentType = resp.headers['content-type'] ?? '';
      if (!contentType.contains('text/event-stream')) {
        final text = await resp.stream.bytesToString();
        final data = jsonDecode(text) as Map<String, dynamic>;
        final content = data['choices']?[0]?['message']?['content']?.toString() ?? '';
        if (content.isNotEmpty) yield content;
        return;
      }
      var buffer = '';
      await for (final chunk in resp.stream.transform(utf8.decoder)) {
        buffer += chunk;
        final lines = buffer.split('\n');
        buffer = lines.removeLast();
        for (final line in lines) {
          final t = line.trim();
          if (!t.startsWith('data:')) continue;
          final payload = t.substring(5).trim();
          if (payload == '[DONE]') return;
          try {
            final data = jsonDecode(payload) as Map<String, dynamic>;
            final content = data['choices']?[0]?['delta']?['content']?.toString() ?? '';
            if (content.isNotEmpty) yield content;
          } catch (_) {}
        }
      }
    } finally {
      client.close();
    }
  }

  Future<AiGrade> grade(Question q, String userAnswer) async {
    if (!app.aiConfigured) throw AiNotConfiguredException();
    final prompt = '''你是河南单招考试阅卷老师。请判断学生答案是否正确。
只输出 JSON，不要输出其他文字，格式：
{"correct": true, "feedback": "简短评语"}
题目：
${_questionText(q)}
学生答案：$userAnswer
''';
    final body = jsonEncode({
      'model': app.aiModel.trim(),
      'stream': false,
      'temperature': 0.1,
      'messages': [
        {'role': 'system', 'content': '你是严谨的阅卷老师。只输出指定 JSON。'},
        {'role': 'user', 'content': prompt},
      ],
    });
    final resp = await http
        .post(_uri, headers: _headers, body: body)
        .timeout(const Duration(seconds: 120));
    if (resp.statusCode != 200) {
      throw Exception('AI 判分失败（${resp.statusCode}）');
    }
    final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    final content = data['choices']?[0]?['message']?['content']?.toString() ?? '';
    final start = content.indexOf('{');
    final end = content.lastIndexOf('}');
    if (start >= 0 && end > start) {
      try {
        final m = jsonDecode(content.substring(start, end + 1)) as Map<String, dynamic>;
        return AiGrade(
          correct: m['correct'] == true || m['correct'] == 'true',
          feedback: m['feedback']?.toString() ?? '',
        );
      } catch (_) {}
    }
    return AiGrade(
      correct: content.contains('正确') || content.toLowerCase().contains('true'),
      feedback: content,
    );
  }

  Future<AiGradeResult> gradeRubric(Question q, String userAnswer) async {
    if (!app.aiConfigured) throw AiNotConfiguredException();
    final maxScore = q.points > 0 ? q.points.toDouble() : 1.0;
    final material = (q.material ?? '').trim();
    final rubric = q.explanation.trim();
    final prompt = '''你是河南单招考试阅卷老师。请严格依据参考答案和评分细则给分，不要因为学生表述与参考答案不同就扣分。
题目：
${q.stem}

${material.isEmpty ? '' : '材料：\n$material\n'}
参考答案：
${q.answer}

评分细则/评分要点：
${rubric.isEmpty ? '没有独立评分细则，请依据参考答案和题目分值合理分步给分。' : rubric}

我的答案：
${userAnswer.trim().isEmpty ? '（未作答）' : userAnswer}

满分：$maxScore 分。请逐条判断得分点，只能输出一个 JSON 对象，不要输出其他文字：
{"score": 0, "max_score": $maxScore, "hit_points": ["得分点1（得1分）", "得分点2（得2分）"], "missed_points": ["未命中的得分点"], "issues": "主要问题", "improvement": "怎么改"}
''';
    final body = jsonEncode({
      'model': app.aiModel.trim(),
      'stream': false,
      'temperature': 0.1,
      'messages': [
        {'role': 'system', 'content': '你是严谨的阅卷老师。按评分细则给分，只输出指定 JSON。'},
        {'role': 'user', 'content': prompt},
      ],
    });
    final resp = await http
        .post(_uri, headers: _headers, body: body)
        .timeout(const Duration(seconds: 120));
    if (resp.statusCode != 200) {
      final text = utf8.decode(resp.bodyBytes, allowMalformed: true);
      throw Exception('AI 批改失败（${resp.statusCode}）：${text.substring(0, min(text.length, 180))}');
    }
    final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    final content = data['choices']?[0]?['message']?['content']?.toString() ?? '';
    final start = content.indexOf('{');
    final end = content.lastIndexOf('}');
    if (start < 0 || end <= start) {
      throw Exception('AI 批改结果格式不正确，请重试');
    }
    try {
      final m = jsonDecode(content.substring(start, end + 1)) as Map<String, dynamic>;
      final parsed = AiGradeResult.fromJson(m);
      return AiGradeResult(
        score: parsed.score.clamp(0, maxScore).toDouble(),
        maxScore: maxScore,
        hitPoints: parsed.hitPoints,
        missedPoints: parsed.missedPoints,
        issues: parsed.issues,
        improvement: parsed.improvement,
      );
    } catch (_) {
      throw Exception('AI 批改结果无法解析，请重试');
    }
  }
}

// ---------------------------------------------------------------------------
// 仓储
// ---------------------------------------------------------------------------
class QuestionRepository {
  Future<Database> get _db => DatabaseHelper.instance.database;

  Future<List<Paper>> getPapers({String? subject}) async {
    final db = await _db;
    final rows = await db.query(
      'papers',
      where: subject == null ? null : 'subject = ?',
      whereArgs: subject == null ? null : [subject],
      orderBy: 'sort_order ASC',
    );
    return rows.map(Paper.fromMap).toList();
  }

  Future<Paper?> getPaper(String id) async {
    final db = await _db;
    final rows = await db.query('papers', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return Paper.fromMap(rows.first);
  }

  Future<List<Question>> getQuestions({
    String? subject,
    String? paperId,
    String? type,
    bool wrongOnly = false,
    bool favoriteOnly = false,
    bool unseenOnly = false,
  }) async {
    final db = await _db;
    final where = <String>['1 = 1'];
    final args = <Object?>[];
    if (subject != null) {
      where.add('q.subject = ?');
      args.add(subject);
    }
    if (paperId != null) {
      where.add('q.paper_id = ?');
      args.add(paperId);
    } else {
      // 同一道题可能在多套来源试卷里出现；刷题题库只保留一条，
      // 试卷模式仍按 paper_id 取该卷的全部题。
      where.add('q.bank_visible = 1');
    }
    if (type != null) {
      where.add('q.type = ?');
      args.add(type);
    }
    if (wrongOnly) where.add('s.is_wrong_active = 1');
    if (favoriteOnly) where.add('s.is_favorite = 1');
    if (unseenOnly) where.add('(s.seen_count IS NULL OR s.seen_count = 0)');
    final sql = '''
      SELECT q.* FROM questions q
      LEFT JOIN user_question_state s ON s.question_id = q.id
      WHERE ${where.join(' AND ')}
      ORDER BY q.paper_id, q.paper_order
    ''';
    final rows = await db.rawQuery(sql, args);
    return rows.map(Question.fromMap).toList();
  }

  Future<List<Question>> getQuestionsForPaper(String paperId) =>
      getQuestions(paperId: paperId);

  Future<Map<String, Map<String, Object?>>> getAllStates() async {
    final db = await _db;
    final rows = await db.query('user_question_state');
    final map = <String, Map<String, Object?>>{};
    for (final r in rows) {
      map[r['question_id'] as String] = Map<String, Object?>.from(r);
    }
    return map;
  }

  Future<int> getDueCount({String? subject, bool wrongOnly = false, bool favoriteOnly = false}) async {
    final db = await _db;
    final where = <String>['s.seen_count > 0', 's.next_review_at IS NOT NULL', 's.next_review_at <= ?'];
    final args = <Object?>[DateTime.now().toUtc().toIso8601String()];
    if (subject != null) {
      where.add('s.subject = ?');
      args.add(subject);
    }
    if (wrongOnly) where.add('s.is_wrong_active = 1');
    if (favoriteOnly) where.add('s.is_favorite = 1');
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM user_question_state s '
      'JOIN questions q ON q.id = s.question_id '
      'WHERE q.bank_visible = 1 AND ${where.join(' AND ')}',
      args,
    );
    return (rows.first['c'] as num?)?.toInt() ?? 0;
  }

  Future<void> _ensureState(String questionId, String subject) async {
    final db = await _db;
    final rows = await db.query('user_question_state',
        where: 'question_id = ?', whereArgs: [questionId], limit: 1);
    if (rows.isEmpty) {
      await db.insert('user_question_state', {
        'question_id': questionId,
        'subject': subject,
        'seen_count': 0,
        'correct_count': 0,
        'wrong_count': 0,
        'is_favorite': 0,
        'is_wrong_active': 0,
        'interval_index': -1,
        'correct_streak': 0,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    }
  }

  Future<void> setFavorite(Question q, bool value) async {
    await _ensureState(q.id, q.subject);
    final db = await _db;
    await db.update('user_question_state', {'is_favorite': value ? 1 : 0},
        where: 'question_id = ?', whereArgs: [q.id]);
  }

  Future<void> setWrongActive(Question q, bool value) async {
    await _ensureState(q.id, q.subject);
    final db = await _db;
    await db.update('user_question_state', {'is_wrong_active': value ? 1 : 0},
        where: 'question_id = ?', whereArgs: [q.id]);
  }

  Future<void> recordAnswer(Question q, bool correct, String userAnswer, String mode,
      {String? paperId}) async {
    await _ensureState(q.id, q.subject);
    final db = await _db;
    final rows = await db.query('user_question_state',
        where: 'question_id = ?', whereArgs: [q.id], limit: 1);
    final s = rows.first;
    final now = DateTime.now().toUtc();
    final nowIso = now.toIso8601String();
    var intervalIndex = (s['interval_index'] as num?)?.toInt() ?? -1;
    final oldStreak = (s['correct_streak'] as num?)?.toInt() ?? 0;
    var streak = oldStreak;
    String nextReview;
    if (correct) {
      intervalIndex = (intervalIndex + 1).clamp(0, 4).toInt();
      final days = [1, 3, 7, 15, 30][intervalIndex];
      nextReview = now.add(Duration(days: days)).toIso8601String();
      streak = oldStreak + 1;
    } else {
      intervalIndex = 0;
      nextReview = now.add(const Duration(days: 1)).toIso8601String();
      streak = 0;
    }
    final seen = ((s['seen_count'] as num?)?.toInt() ?? 0) + 1;
    final correctCount = ((s['correct_count'] as num?)?.toInt() ?? 0) + (correct ? 1 : 0);
    final wrongCount = ((s['wrong_count'] as num?)?.toInt() ?? 0) + (correct ? 0 : 1);
    await db.update(
      'user_question_state',
      {
        'seen_count': seen,
        'correct_count': correctCount,
        'wrong_count': wrongCount,
        'is_wrong_active': correct
            ? ((s['is_wrong_active'] as num?)?.toInt() ?? 0)
            : 1,
        'last_answer': userAnswer,
        'last_answered_at': nowIso,
        'last_review_at': nowIso,
        'next_review_at': nextReview,
        'interval_index': intervalIndex,
        'correct_streak': streak,
        'updated_at': nowIso,
      },
      where: 'question_id = ?',
      whereArgs: [q.id],
    );
    await db.insert('answer_logs', {
      'question_id': q.id,
      'mode': mode,
      'paper_id': paperId,
      'user_answer': userAnswer,
      'is_correct': correct ? 1 : 0,
      'answered_at': nowIso,
      'duration_ms': 0,
    });
  }

  Future<Map<String, Object?>> getOverallStats() async {
    final db = await _db;
    final totalQ = (await db.rawQuery('SELECT COUNT(*) c FROM questions WHERE bank_visible = 1')).first['c'] as int;
    final seenQ = (await db.rawQuery(
            'SELECT COUNT(*) c FROM user_question_state s JOIN questions q ON q.id = s.question_id '
            'WHERE q.bank_visible = 1 AND s.seen_count > 0'))
        .first['c'] as int;
    final sums = (await db.rawQuery(
            'SELECT COALESCE(SUM(s.correct_count),0) c, COALESCE(SUM(s.wrong_count),0) w '
            'FROM user_question_state s JOIN questions q ON q.id = s.question_id WHERE q.bank_visible = 1'))
        .first;
    final wrongActive = (await db.rawQuery(
            'SELECT COUNT(*) c FROM user_question_state s JOIN questions q ON q.id = s.question_id '
            'WHERE q.bank_visible = 1 AND s.is_wrong_active = 1'))
        .first['c'] as int;
    final favorites = (await db.rawQuery(
            'SELECT COUNT(*) c FROM user_question_state s JOIN questions q ON q.id = s.question_id '
            'WHERE q.bank_visible = 1 AND s.is_favorite = 1'))
        .first['c'] as int;
    final logs = (await db.rawQuery(
            'SELECT COUNT(*) c FROM answer_logs l JOIN questions q ON q.id = l.question_id WHERE q.bank_visible = 1'))
        .first['c'] as int;
    final c = (sums['c'] as num?)?.toInt() ?? 0;
    final w = (sums['w'] as num?)?.toInt() ?? 0;
    return {
      'totalQuestions': totalQ,
      'seenQuestions': seenQ,
      'correct': c,
      'wrong': w,
      'wrongActive': wrongActive,
      'favorites': favorites,
      'answerCount': logs,
      'accuracy': (c + w) == 0 ? 0.0 : c / (c + w),
    };
  }

  Future<Map<String, List<Map<String, Object?>>>> getTypeStats() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT q.type, COUNT(*) total, COALESCE(SUM(l.is_correct),0) correct
      FROM answer_logs l JOIN questions q ON q.id = l.question_id
      WHERE q.bank_visible = 1
      GROUP BY q.type
    ''');
    final list = rows.map((r) => Map<String, Object?>.from(r)).toList();
    return {'rows': list};
  }

  Future<List<Map<String, Object?>>> getChapterStats() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT q.chapter, COUNT(*) total, COALESCE(SUM(l.is_correct),0) correct
      FROM answer_logs l JOIN questions q ON q.id = l.question_id
      WHERE q.bank_visible = 1
      GROUP BY q.chapter ORDER BY total DESC LIMIT 20
    ''');
    return rows.map((r) => Map<String, Object?>.from(r)).toList();
  }

  Future<List<Map<String, Object?>>> getPaperHistory() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT ps.*, p.name AS paper_name, p.subject AS subject, p.official_total_score AS full_score
      FROM paper_sessions ps JOIN papers p ON p.id = ps.paper_id
      WHERE ps.status = 'submitted'
      ORDER BY ps.finished_at DESC
    ''');
    return rows.map((r) => Map<String, Object?>.from(r)).toList();
  }

  Future<Map<String, Object?>?> getActiveSession(String paperId) async {
    final db = await _db;
    final rows = await db.query('paper_sessions',
        where: 'paper_id = ? AND status = ?',
        whereArgs: [paperId, 'doing'],
        orderBy: 'id DESC',
        limit: 1);
    if (rows.isEmpty) return null;
    return Map<String, Object?>.from(rows.first);
  }

  Future<int> createSession(String paperId) async {
    final db = await _db;
    final now = DateTime.now().toUtc().toIso8601String();
    return db.insert('paper_sessions', {
      'paper_id': paperId,
      'started_at': now,
      'updated_at': now,
      'current_index': 0,
      'answers_json': '{}',
      'marked_json': '[]',
      'status': 'doing',
    });
  }

  Future<void> updateSession(int id,
      {required int currentIndex, required Map<String, String> answers, required Set<String> marked}) async {
    final db = await _db;
    await db.update(
      'paper_sessions',
      {
        'current_index': currentIndex,
        'answers_json': jsonEncode(answers),
        'marked_json': jsonEncode(marked.toList()),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> finishSession(int id, int score, int correct, int total) async {
    final db = await _db;
    await db.update(
      'paper_sessions',
      {
        'status': 'submitted',
        'finished_at': DateTime.now().toUtc().toIso8601String(),
        'score': score,
        'correct_count': correct,
        'total_count': total,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int?> getBestScore(String paperId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      'SELECT MAX(score) s FROM paper_sessions WHERE paper_id = ? AND status = ?',
      [paperId, 'submitted'],
    );
    final v = rows.first['s'];
    return v == null ? null : (v as num).toInt();
  }

  Future<Paper?> getPaperById(String id) async {
    final db = await _db;
    final rows = await db.query('papers', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Paper.fromMap(Map<String, Object?>.from(rows.first));
  }

  Future<void> updateSessionScore(int id, num score) async {
    final db = await _db;
    await db.update(
      'paper_sessions',
      {'score': score, 'updated_at': DateTime.now().toUtc().toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> saveAiGrade(int sessionId, String questionId, AiGradeResult grade, String userAnswer) async {
    final db = await _db;
    await db.insert(
      'paper_ai_grades',
      {
        'session_id': sessionId,
        'question_id': questionId,
        'result_json': jsonEncode(grade.toJson()),
        'score': grade.score,
        'max_score': grade.maxScore,
        'status': 'graded',
        'error': null,
        'user_answer': userAnswer,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> saveAiError(int sessionId, String questionId, String error, String userAnswer) async {
    final db = await _db;
    await db.insert(
      'paper_ai_grades',
      {
        'session_id': sessionId,
        'question_id': questionId,
        'result_json': null,
        'score': 0,
        'max_score': 0,
        'status': 'error',
        'error': error,
        'user_answer': userAnswer,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<PaperResult?> loadPaperResult(int sessionId) async {
    final db = await _db;
    final rows = await db.query('paper_sessions', where: 'id = ?', whereArgs: [sessionId], limit: 1);
    if (rows.isEmpty) return null;
    final session = Map<String, Object?>.from(rows.first);
    final paper = await getPaperById(session['paper_id'] as String);
    if (paper == null) return null;
    final questions = await getQuestionsForPaper(paper.id);
    final answers = <String, String>{};
    final aj = session['answers_json'] as String?;
    if (aj != null && aj.isNotEmpty) {
      try {
        answers.addAll(Map<String, String>.from(jsonDecode(aj) as Map));
      } catch (_) {}
    }
    final gradeRows = await db.query('paper_ai_grades', where: 'session_id = ?', whereArgs: [sessionId]);
    final grades = <String, AiGradeResult>{};
    final errors = <String, String>{};
    for (final row in gradeRows) {
      final qid = row['question_id'] as String;
      final rj = row['result_json'] as String?;
      if (row['status'] == 'graded' && rj != null && rj.isNotEmpty) {
        try {
          grades[qid] = AiGradeResult.fromJson(Map<String, dynamic>.from(jsonDecode(rj) as Map));
        } catch (_) {}
      } else if (row['status'] == 'error') {
        errors[qid] = (row['error'] as String?) ?? 'AI 批改失败';
      }
    }
    return PaperResult(
      paper: paper,
      sessionId: sessionId,
      questions: questions,
      answers: answers,
      aiGrades: grades,
      aiErrors: errors,
    );
  }

  Future<String?> getScratch(String questionId) async {
    final db = await _db;
    final rows = await db.query('scratch_notes',
        columns: ['strokes_json'], where: 'question_id = ?', whereArgs: [questionId], limit: 1);
    return rows.isEmpty ? null : rows.first['strokes_json'] as String?;
  }

  Future<void> saveScratch(String questionId, String strokesJson) async {
    final db = await _db;
    await db.insert(
      'scratch_notes',
      {
        'question_id': questionId,
        'strokes_json': strokesJson,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}

// ---------------------------------------------------------------------------
// 刷题控制器
// ---------------------------------------------------------------------------
class PracticeController extends ChangeNotifier {
  final QuestionRepository repo;
  final AppState app;
  final String mode;
  final String? subject;
  final String? paperId;
  final String? type;

  List<Question> queue = [];
  List<QuestionOption> displayOptions = [];
  int index = 0;
  Question? current;
  bool loading = true;
  bool answered = false;
  bool? lastCorrect;
  String? lastUserAnswer;
  String? aiFeedback;
  bool aiLoading = false;
  bool awaitingSelfAssessment = false;
  bool finished = false;
  bool currentFavorite = false;
  int correctCount = 0;
  int answeredCount = 0;

  PracticeController({
    required this.repo,
    required this.app,
    required this.mode,
    this.subject,
    this.paperId,
    this.type,
  });

  Future<void> start() async {
    loading = true;
    finished = false;
    notifyListeners();
    List<Question> base;
    if (mode == 'wrong') {
      base = await repo.getQuestions(subject: subject, paperId: paperId, type: type, wrongOnly: true);
    } else if (mode == 'favorite') {
      base = await repo.getQuestions(subject: subject, paperId: paperId, type: type, favoriteOnly: true);
    } else if (mode == 'unseen') {
      base = await repo.getQuestions(subject: subject, paperId: paperId, type: type, unseenOnly: true);
    } else {
      base = await repo.getQuestions(subject: subject, paperId: paperId, type: type);
    }
    final states = await repo.getAllStates();
    final now = DateTime.now().toUtc();
    final due = <Question>[];
    final unseen = <Question>[];
    final others = <Question>[];
    for (final q in base) {
      final s = states[q.id];
      final seen = ((s?['seen_count'] as num?)?.toInt() ?? 0) > 0;
      if (!seen) {
        unseen.add(q);
        continue;
      }
      final nr = s?['next_review_at'] as String?;
      if (nr != null && DateTime.parse(nr).isBefore(now)) {
        due.add(q);
      } else {
        others.add(q);
      }
    }
    due.sort((a, b) {
      final sa = states[a.id]?['next_review_at'] as String? ?? '';
      final sb = states[b.id]?['next_review_at'] as String? ?? '';
      return sa.compareTo(sb);
    });
    final random = Random();
    unseen.shuffle(random);
    others.shuffle(random);
    if (mode == 'unseen') {
      queue = unseen;
    } else {
      queue = [...due, ...unseen, ...others];
    }
    index = 0;
    answered = false;
    lastCorrect = null;
    lastUserAnswer = null;
    aiFeedback = null;
    awaitingSelfAssessment = false;
    correctCount = 0;
    answeredCount = 0;
    finished = queue.isEmpty;
    current = queue.isEmpty ? null : queue.first;
    currentFavorite = current == null
        ? false
        : ((states[current!.id]?['is_favorite'] as num?)?.toInt() ?? 0) == 1;
    loading = false;
    displayOptions = current == null ? [] : _optionsFor(current!);
    notifyListeners();
  }

  List<QuestionOption> _optionsFor(Question q) {
    final list = List<QuestionOption>.from(q.options);
    if (app.shuffleOptions) list.shuffle(Random(q.id.hashCode));
    return list;
  }

  Future<void> submitAnswer(String userAnswer, {bool? selfCorrect}) async {
    if (answered || current == null) return;
    final q = current!;
    bool? correct;
    aiFeedback = null;
    if (q.type == 'single' || q.type == 'multiple' || q.type == 'judge' || q.type == 'fill') {
      correct = Grader.check(q, userAnswer);
    } else {
      if (selfCorrect != null) {
        correct = selfCorrect;
      } else if (app.aiConfigured) {
        aiLoading = true;
        notifyListeners();
        try {
          final grade = await AiService(app).grade(q, userAnswer);
          correct = grade.correct;
          aiFeedback = grade.feedback;
        } catch (e) {
          correct = false;
          aiFeedback = 'AI 判分失败：$e';
        }
        aiLoading = false;
      } else {
        awaitingSelfAssessment = true;
        lastUserAnswer = userAnswer;
        notifyListeners();
        return;
      }
    }
    lastUserAnswer = userAnswer;
    lastCorrect = correct;
    answered = true;
    awaitingSelfAssessment = false;
    await repo.recordAnswer(q, correct, userAnswer, mode, paperId: q.paperId);
    if (correct) correctCount++;
    answeredCount++;
    notifyListeners();
  }

  Future<void> selfAssess(bool correct) async {
    if (current == null || lastUserAnswer == null) return;
    final q = current!;
    lastCorrect = correct;
    answered = true;
    awaitingSelfAssessment = false;
    await repo.recordAnswer(q, correct, lastUserAnswer!, mode, paperId: q.paperId);
    if (correct) correctCount++;
    answeredCount++;
    notifyListeners();
  }

  Future<void> toggleFavorite() async {
    if (current == null) return;
    currentFavorite = !currentFavorite;
    await repo.setFavorite(current!, currentFavorite);
    notifyListeners();
  }

  void next() {
    if (index + 1 >= queue.length) {
      finished = true;
      notifyListeners();
      return;
    }
    index++;
    current = queue[index];
    answered = false;
    lastCorrect = null;
    lastUserAnswer = null;
    aiFeedback = null;
    awaitingSelfAssessment = false;
    displayOptions = _optionsFor(current!);
    notifyListeners();
  }
}

// ---------------------------------------------------------------------------
// 试卷控制器
// ---------------------------------------------------------------------------
class PaperResult {
  final Paper paper;
  final int sessionId;
  final List<Question> questions;
  final Map<String, String> answers;
  final Map<String, AiGradeResult> aiGrades;
  final Map<String, String> aiErrors;
  const PaperResult({
    required this.paper,
    required this.sessionId,
    required this.questions,
    required this.answers,
    this.aiGrades = const {},
    this.aiErrors = const {},
  });

  int get objectiveCount => questions.where((q) => !q.isAiSubjective).length;
  int get subjectiveCount => questions.length - objectiveCount;
  int get objectiveFullScore =>
      questions.where((q) => !q.isAiSubjective).fold(0, (s, q) => s + q.points);
  int get subjectiveMaxScore =>
      questions.where((q) => q.isAiSubjective).fold(0, (s, q) => s + q.points);

  int get objectiveCorrectCount {
    var n = 0;
    for (final q in questions) {
      if (q.isAiSubjective) continue;
      if (Grader.check(q, answers[q.id] ?? '')) n++;
    }
    return n;
  }

  int get objectiveScore {
    var s = 0;
    for (final q in questions) {
      if (q.isAiSubjective) continue;
      if (Grader.check(q, answers[q.id] ?? '')) s += q.points;
    }
    return s;
  }

  double get subjectiveScore {
    var s = 0.0;
    for (final q in questions) {
      if (!q.isAiSubjective) continue;
      s += aiGrades[q.id]?.score ?? 0;
    }
    return s;
  }

  double get score => objectiveScore + subjectiveScore;
  int get totalScore => paper.officialTotalScore;
  bool get hasSubjective => subjectiveCount > 0;
  int get pendingCount => questions.where((q) => q.isAiSubjective && !aiGrades.containsKey(q.id)).length;

  List<Question> get wrongQuestions {
    final wrong = <Question>[];
    for (final q in questions) {
      if (q.isAiSubjective) {
        final g = aiGrades[q.id];
        if (g != null && q.points > 0 && g.score < q.points * 0.6) wrong.add(q);
      } else if (!Grader.check(q, answers[q.id] ?? '')) {
        wrong.add(q);
      }
    }
    return wrong;
  }
}

class PaperController extends ChangeNotifier {
  final QuestionRepository repo;
  final AppState app;
  final Paper paper;
  List<Question> questions = [];
  Map<String, String> answers = {};
  Set<String> marked = {};
  int index = 0;
  int? sessionId;
  bool loading = true;
  bool submitting = false;
  bool submitted = false;
  PaperResult? result;

  PaperController({required this.repo, required this.app, required this.paper});

  Question? get current => index >= 0 && index < questions.length ? questions[index] : null;

  List<QuestionOption> displayOptionsFor(Question q) {
    final list = List<QuestionOption>.from(q.options);
    if (app.shuffleOptions) list.shuffle(Random(q.id.hashCode));
    return list;
  }

  Future<void> start() async {
    loading = true;
    notifyListeners();
    questions = await repo.getQuestionsForPaper(paper.id);
    final active = await repo.getActiveSession(paper.id);
    if (active != null) {
      sessionId = (active['id'] as num).toInt();
      index = (active['current_index'] as num?)?.toInt() ?? 0;
      final a = active['answers_json'] as String?;
      if (a != null && a.isNotEmpty) {
        answers = Map<String, String>.from(jsonDecode(a) as Map);
      }
      final m = active['marked_json'] as String?;
      if (m != null && m.isNotEmpty) {
        marked = Set<String>.from((jsonDecode(m) as List).map((e) => e.toString()));
      }
    } else {
      sessionId = await repo.createSession(paper.id);
    }
    if (index >= questions.length) index = 0;
    loading = false;
    notifyListeners();
  }

  Future<void> save() async {
    if (sessionId == null) return;
    await repo.updateSession(sessionId!, currentIndex: index, answers: answers, marked: marked);
  }

  void selectSingle(String key) {
    if (current == null) return;
    answers[current!.id] = key;
    save();
    notifyListeners();
  }

  void toggleMultiple(String key) {
    if (current == null) return;
    final q = current!;
    final cur = (answers[q.id] ?? '').toUpperCase().replaceAll(RegExp(r'[^A-Z]'), '').split('')..sort();
    if (cur.contains(key)) {
      cur.remove(key);
    } else {
      cur.add(key);
    }
    cur.sort();
    answers[q.id] = cur.join();
    save();
    notifyListeners();
  }

  void setText(String text) {
    if (current == null) return;
    answers[current!.id] = text;
    save();
    notifyListeners();
  }

  void toggleMark() {
    if (current == null) return;
    if (marked.contains(current!.id)) {
      marked.remove(current!.id);
    } else {
      marked.add(current!.id);
    }
    save();
    notifyListeners();
  }

  void goTo(int i) {
    if (i < 0 || i >= questions.length) return;
    index = i;
    save();
    notifyListeners();
  }

  Future<PaperResult?> submit() async {
    if (submitted || submitting) return result;
    submitting = true;
    notifyListeners();
    var correctCount = 0;
    var score = 0;
    for (final q in questions) {
      final ua = answers[q.id] ?? '';
      // 主观题交卷时不自动判错、不按 0 分处理，等待结果页的 AI 批改。
      if (q.isAiSubjective) continue;
      final correct = Grader.check(q, ua);
      if (correct) {
        correctCount++;
        score += q.points;
      }
      await repo.recordAnswer(q, correct, ua, 'paper', paperId: paper.id);
    }
    await repo.finishSession(sessionId ?? 0, score, correctCount, questions.length);
    result = PaperResult(
      paper: paper,
      sessionId: sessionId ?? 0,
      questions: List<Question>.from(questions),
      answers: Map<String, String>.from(answers),
    );
    submitting = false;
    submitted = true;
    notifyListeners();
    return result;
  }
}
