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
const Map<String, String> aiPromptLabels = {
  'explain': '讲解',
  'grade': '批改',
  'wrong_analysis': '错题分析',
  'generate': '出题',
  'study_analysis': '学情分析',
  'qa': '问答',
};

const List<String> aiPromptOrder = [
  'explain',
  'grade',
  'wrong_analysis',
  'generate',
  'study_analysis',
  'qa',
];

const Map<String, String> defaultAiPrompts = {
  'explain': '你是河南单招考试辅导老师。请用简洁易懂的中文讲解题目：先给出答案，再解释为什么，指出易错点。不要编造题目信息。',
  'grade': '你是河南单招考试阅卷老师。请严格依据参考答案和评分细则给分，不要因为学生表述与参考答案不同就扣分。逐条判断得分点。',
  'wrong_analysis': '你是河南单招备考教练。根据错题列表分析：错得最多的题型和考点、常见错因、接下来怎么补。用中文，条理清楚，不要编造数据。',
  'generate': '你是河南单招命题老师。请严格按给定科目、题型、数量和难度出题；题目要有唯一答案、完整解析，不得照抄已有题目，不要输出额外文字。',
  'study_analysis': '你是河南单招学习规划老师。根据做题数据输出：强项、弱项、近期趋势、下阶段建议。要基于数据，不要编造。',
  'qa': '你是河南单招考试答疑老师。按所选科目的答题方式进行讲解：先结论，再步骤或理由，必要时指出易错点。',
};

class AppState extends ChangeNotifier {
  bool darkMode = false;
  bool shuffleOptions = false;
  String aiBaseUrl = '';
  String aiApiKey = '';
  String aiModel = '';
  Map<String, String> aiPrompts = {};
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
    final promptRaw = _prefs?.getString('aiPrompts');
    if (promptRaw != null && promptRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(promptRaw) as Map;
        for (final e in decoded.entries) {
          aiPrompts[e.key.toString()] = e.value.toString();
        }
      } catch (_) {}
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

  String promptFor(String key) {
    final custom = aiPrompts[key]?.trim() ?? '';
    return custom.isNotEmpty ? aiPrompts[key]! : defaultAiPrompts[key] ?? '';
  }

  Future<void> setAiPrompt(String key, String value) async {
    final text = value.trim();
    if (text.isEmpty || text == defaultAiPrompts[key]) {
      aiPrompts.remove(key);
    } else {
      aiPrompts[key] = text;
    }
    notifyListeners();
    await _prefs?.setString('aiPrompts', jsonEncode(aiPrompts));
  }

  Future<void> resetAiPrompt(String key) async {
    aiPrompts.remove(key);
    notifyListeners();
    await _prefs?.setString('aiPrompts', jsonEncode(aiPrompts));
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
  bool get isAiGenerated => source == 'AI 出题';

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
      version: 5,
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
      '''CREATE TABLE IF NOT EXISTS material_marks (
        question_id TEXT PRIMARY KEY, ranges_json TEXT NOT NULL, updated_at TEXT
      )''',
      '''CREATE TABLE IF NOT EXISTS ai_followups (
        context_key TEXT PRIMARY KEY,
        initial_content TEXT,
        messages_json TEXT NOT NULL,
        updated_at TEXT
      )''',
      '''CREATE TABLE IF NOT EXISTS ai_chats (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject TEXT NOT NULL,
        title TEXT,
        created_at TEXT,
        updated_at TEXT
      )''',
      '''CREATE TABLE IF NOT EXISTS ai_chat_messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        chat_id INTEGER NOT NULL,
        role TEXT NOT NULL,
        content TEXT NOT NULL,
        created_at TEXT
      )''',
      '''CREATE TABLE IF NOT EXISTS ai_question_batches (
        id TEXT PRIMARY KEY,
        subject TEXT NOT NULL,
        type TEXT NOT NULL,
        count INTEGER NOT NULL,
        difficulty TEXT NOT NULL,
        created_at TEXT
      )''',
      '''CREATE TABLE IF NOT EXISTS ai_generated_questions (
        id TEXT PRIMARY KEY, subject TEXT NOT NULL, paper_id TEXT NOT NULL,
        paper_name TEXT NOT NULL, paper_order INTEGER NOT NULL,
        type TEXT NOT NULL, type_label TEXT, stem TEXT NOT NULL, material TEXT,
        options_json TEXT NOT NULL, answer TEXT NOT NULL, accepted_answers_json TEXT,
        explanation TEXT, image_path TEXT, image_paths_json TEXT,
        chapter TEXT, topic TEXT, points INTEGER NOT NULL DEFAULT 0,
        answer_type TEXT, grading_mode TEXT,
        is_auto_gradable INTEGER NOT NULL DEFAULT 0,
        is_original INTEGER NOT NULL DEFAULT 0,
        supplement_note TEXT, confidence TEXT, note TEXT, source TEXT,
        year INTEGER, source_url TEXT, content_hash TEXT,
        bank_visible INTEGER NOT NULL DEFAULT 0,
        batch_id TEXT NOT NULL, difficulty TEXT, created_at TEXT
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
      'CREATE INDEX IF NOT EXISTS idx_ai_chat_messages_chat ON ai_chat_messages(chat_id, id)',
      'CREATE INDEX IF NOT EXISTS idx_ai_generated_batch ON ai_generated_questions(batch_id, paper_order)',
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

  Stream<String> streamChat(List<Map<String, String>> messages, {double temperature = 0.4}) async* {
    if (!app.aiConfigured) throw AiNotConfiguredException();
    final client = http.Client();
    try {
      final body = jsonEncode({
        'model': app.aiModel.trim(),
        'stream': true,
        'temperature': temperature,
        'messages': messages,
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

  Future<String> chat(List<Map<String, String>> messages,
      {double temperature = 0.4, int timeoutSeconds = 120}) async {
    if (!app.aiConfigured) throw AiNotConfiguredException();
    final body = jsonEncode({
      'model': app.aiModel.trim(),
      'stream': false,
      'temperature': temperature,
      'messages': messages,
    });
    final resp = await http
        .post(_uri, headers: _headers, body: body)
        .timeout(Duration(seconds: timeoutSeconds));
    if (resp.statusCode != 200) {
      final text = utf8.decode(resp.bodyBytes, allowMalformed: true);
      throw Exception('AI 请求失败（${resp.statusCode}）：${text.substring(0, min(text.length, 200))}');
    }
    final data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    return data['choices']?[0]?['message']?['content']?.toString() ?? '';
  }

  Stream<String> explain(Question q) => streamChat([
        {'role': 'system', 'content': app.promptFor('explain')},
        {'role': 'user', 'content': _questionText(q)},
      ]);

  Future<AiGrade> grade(Question q, String userAnswer) async {
    if (!app.aiConfigured) throw AiNotConfiguredException();
    final prompt = '''请判断学生答案是否正确。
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
        {'role': 'system', 'content': app.promptFor('grade')},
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
    final prompt = '''请严格依据参考答案和评分细则给分，不要因为学生表述与参考答案不同就扣分。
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
        {'role': 'system', 'content': app.promptFor('grade')},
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

  Stream<String> qaStream(String subject, List<Map<String, String>> history) {
    final sys = '${app.promptFor('qa')}\n当前科目：$subject。请按该科目的知识范围和答题方式回答。';
    return streamChat([
      {'role': 'system', 'content': sys},
      ...history,
    ]);
  }

  Stream<String> followUp({
    required Question q,
    required String userAnswer,
    required String existingContent,
    required List<Map<String, String>> history,
    required String question,
  }) {
    final ctx = StringBuffer()
      ..writeln('以下是一道题及其已有讲解/批改内容，请你基于这些内容回答后续追问：')
      ..writeln(_questionText(q))
      ..writeln('我的答案：${userAnswer.trim().isEmpty ? '（未作答）' : userAnswer}')
      ..writeln('已有讲解/批改：')
      ..writeln(existingContent);
    return streamChat([
      {'role': 'system', 'content': '${app.promptFor('qa')}\n你正在为用户针对已有讲解/批改内容继续追问。要结合上下文作答，不要重复整段原文。'},
      {'role': 'user', 'content': ctx.toString()},
      ...history,
      {'role': 'user', 'content': question},
    ]);
  }

  Future<String> analyzeWrong({required String scope, required List<Map<String, Object?>> items}) async {
    final b = StringBuffer('分析范围：$scope\n共 ${items.length} 道错题。\n');
    for (var i = 0; i < items.length; i++) {
      final e = items[i];
      b.writeln('${i + 1}. 科目：${e['subject']}；题型：${e['type']}；答错次数：${e['wrongCount']}');
      if ((e['stem'] ?? '').toString().trim().isNotEmpty) b.writeln('题干：${e['stem']}');
      if ((e['material'] ?? '').toString().trim().isNotEmpty) b.writeln('材料：${e['material']}');
      b.writeln('我的错误答案：${e['myAnswer'] ?? '（无记录）'}');
      b.writeln('解析：${e['explanation'] ?? ''}');
      b.writeln();
    }
    return chat([
      {'role': 'system', 'content': app.promptFor('wrong_analysis')},
      {'role': 'user', 'content': b.toString()},
    ], temperature: 0.35, timeoutSeconds: 180);
  }

  Future<String> studyAnalysis(String dataSummary) async {
    return chat([
      {'role': 'system', 'content': app.promptFor('study_analysis')},
      {'role': 'user', 'content': '以下是本机学习数据：\n$dataSummary\n请输出强弱项、趋势和下阶段建议。'},
    ], temperature: 0.35, timeoutSeconds: 180);
  }

  Future<List<Map<String, dynamic>>> generateQuestions({
    required String subject,
    required String type,
    required int count,
    required String difficulty,
  }) async {
    const labels = {
      'single': '单选',
      'multiple': '多选',
      'judge': '判断',
      'fill': '填空',
      'short': '简答',
      'solve': '解答',
      'essay': '作文',
    };
    final typeLabel = labels[type] ?? type;
    final prompt = '''
请为河南单招考试出 $count 道题。
科目：$subject
题型：$typeLabel（$type）
难度：$difficulty

只输出一个 JSON 对象，不要输出其他文字；数字题和选择题必须有明确、唯一、可判定的答案，并提供详细解析。
格式：
{"questions":[{"stem":"题干","material":null,"options":[{"key":"A","text":"选项"}],"answer":"A","accepted_answers":["A"],"explanation":"解析","points":2}]}
要求：
- options 仅选择题/判断题使用；判断题也给出选项和答案。
- 填空题 answer 填答案文本，accepted_answers 可列出可接受写法。
- 简答/解答/作文 answer 填参考答案或要点，不要编造不存在的条件。
- 必须严格输出 $count 道题，每题与指定题型一致。
''';
    final content = await chat([
      {'role': 'system', 'content': app.promptFor('generate')},
      {'role': 'user', 'content': prompt},
    ], temperature: 0.7, timeoutSeconds: 180);
    final start = content.indexOf('{');
    final end = content.lastIndexOf('}');
    List<dynamic> raw = [];
    if (start >= 0 && end > start) {
      try {
        final map = jsonDecode(content.substring(start, end + 1)) as Map<String, dynamic>;
        raw = (map['questions'] as List?) ?? const [];
      } catch (_) {
        raw = [];
      }
    }
    if (raw.isEmpty) {
      final a = content.indexOf('[');
      final b = content.lastIndexOf(']');
      if (a >= 0 && b > a) {
        try {
          raw = jsonDecode(content.substring(a, b + 1)) as List;
        } catch (_) {
          raw = [];
        }
      }
    }
    if (raw.isEmpty) throw Exception('AI 出题返回格式无法解析，请重试');
    final out = <Map<String, dynamic>>[];
    for (final e in raw) {
      if (e is Map) {
        final m = Map<String, dynamic>.from(e);
        if ((m['stem'] ?? '').toString().trim().isNotEmpty &&
            (m['answer'] ?? '').toString().trim().isNotEmpty) {
          out.add(m);
        }
      }
    }
    if (out.isEmpty) throw Exception('AI 没有返回可用题目，请重试');
    return out;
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
    final out = rows.map(Question.fromMap).toList();
    // 错题本/收藏允许出现 AI 现场出的题（独立表），但不混进正式刷题题库。
    if (paperId == null && (wrongOnly || favoriteOnly)) {
      out.addAll(await _getAiQuestionsForState(
        subject: subject,
        type: type,
        wrongOnly: wrongOnly,
      ));
    }
    return out;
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
    final totalQ = (await db.rawQuery(
            'SELECT (SELECT COUNT(*) FROM questions WHERE bank_visible = 1) '
            '+ (SELECT COUNT(*) FROM ai_generated_questions) AS c'))
        .first['c'] as int;
    final seenQ = (await db.rawQuery(
            'SELECT COUNT(*) c FROM user_question_state s WHERE s.seen_count > 0 AND ('
            'EXISTS (SELECT 1 FROM questions q WHERE q.id = s.question_id AND q.bank_visible = 1) OR '
            'EXISTS (SELECT 1 FROM ai_generated_questions a WHERE a.id = s.question_id))'))
        .first['c'] as int;
    final sums = (await db.rawQuery(
            'SELECT COALESCE(SUM(correct_count),0) c, COALESCE(SUM(wrong_count),0) w FROM ('
            'SELECT s.correct_count AS correct_count, s.wrong_count AS wrong_count '
            'FROM user_question_state s JOIN questions q ON q.id = s.question_id WHERE q.bank_visible = 1 '
            'UNION ALL '
            'SELECT s.correct_count, s.wrong_count '
            'FROM user_question_state s JOIN ai_generated_questions a ON a.id = s.question_id)'))
        .first;
    final wrongActive = (await db.rawQuery(
            'SELECT COUNT(*) c FROM user_question_state s WHERE s.is_wrong_active = 1 AND ('
            'EXISTS (SELECT 1 FROM questions q WHERE q.id = s.question_id AND q.bank_visible = 1) OR '
            'EXISTS (SELECT 1 FROM ai_generated_questions a WHERE a.id = s.question_id))'))
        .first['c'] as int;
    final favorites = (await db.rawQuery(
            'SELECT COUNT(*) c FROM user_question_state s WHERE s.is_favorite = 1 AND ('
            'EXISTS (SELECT 1 FROM questions q WHERE q.id = s.question_id AND q.bank_visible = 1) OR '
            'EXISTS (SELECT 1 FROM ai_generated_questions a WHERE a.id = s.question_id))'))
        .first['c'] as int;
    final logs = (await db.rawQuery(
            'SELECT (SELECT COUNT(*) FROM answer_logs l JOIN questions q ON q.id = l.question_id '
            'WHERE q.bank_visible = 1) + (SELECT COUNT(*) FROM answer_logs l '
            'JOIN ai_generated_questions a ON a.id = l.question_id) AS c'))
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
      SELECT type, COUNT(*) total, COALESCE(SUM(is_correct),0) correct FROM (
        SELECT q.type AS type, l.is_correct AS is_correct
        FROM answer_logs l JOIN questions q ON q.id = l.question_id
        WHERE q.bank_visible = 1
        UNION ALL
        SELECT a.type AS type, l.is_correct AS is_correct
        FROM answer_logs l JOIN ai_generated_questions a ON a.id = l.question_id
      ) GROUP BY type
    ''');
    final list = rows.map((r) => Map<String, Object?>.from(r)).toList();
    return {'rows': list};
  }

  Future<List<Map<String, Object?>>> getChapterStats() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT chapter, COUNT(*) total, COALESCE(SUM(is_correct),0) correct FROM (
        SELECT q.chapter AS chapter, l.is_correct AS is_correct
        FROM answer_logs l JOIN questions q ON q.id = l.question_id
        WHERE q.bank_visible = 1
        UNION ALL
        SELECT a.chapter AS chapter, l.is_correct AS is_correct
        FROM answer_logs l JOIN ai_generated_questions a ON a.id = l.question_id
      ) GROUP BY chapter ORDER BY total DESC LIMIT 20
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

  // ---- 语文材料划线 / 查找标记 ------------------------------------------------
  Future<List<List<int>>> getMaterialMarks(String questionId) async {
    final db = await _db;
    final rows = await db.query('material_marks',
        columns: ['ranges_json'], where: 'question_id = ?', whereArgs: [questionId], limit: 1);
    if (rows.isEmpty) return [];
    try {
      final raw = jsonDecode((rows.first['ranges_json'] as String?) ?? '[]') as List;
      final out = <List<int>>[];
      for (final e in raw) {
        if (e is List && e.length >= 2) {
          final a = (e[0] as num).toInt();
          final b = (e[1] as num).toInt();
          if (a >= 0 && b > a) out.add([a, b]);
        }
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveMaterialMarks(String questionId, List<List<int>> ranges) async {
    final db = await _db;
    await db.insert(
      'material_marks',
      {
        'question_id': questionId,
        'ranges_json': jsonEncode(ranges),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---- AI 追问记录（按题目/批改上下文保存；讲解正文也按题保存） ------------------
  Future<Map<String, Object?>?> getAiFollowup(String contextKey) async {
    final db = await _db;
    final rows = await db.query('ai_followups',
        where: 'context_key = ?', whereArgs: [contextKey], limit: 1);
    if (rows.isEmpty) return null;
    final messages = <Map<String, String>>[];
    try {
      final raw = jsonDecode((rows.first['messages_json'] as String?) ?? '[]');
      if (raw is List) {
        for (final e in raw) {
          if (e is Map) {
            final role = (e['role'] ?? '').toString();
            final content = (e['content'] ?? '').toString();
            if ((role == 'user' || role == 'assistant') && content.isNotEmpty) {
              messages.add({'role': role, 'content': content});
            }
          }
        }
      }
    } catch (_) {}
    return {
      'initial_content': rows.first['initial_content'],
      'messages': messages,
    };
  }

  Future<void> saveAiFollowupInitial(String contextKey, String initialContent) async {
    final db = await _db;
    final now = DateTime.now().toUtc().toIso8601String();
    final rows = await db.query('ai_followups',
        where: 'context_key = ?', whereArgs: [contextKey], limit: 1);
    if (rows.isEmpty) {
      await db.insert('ai_followups', {
        'context_key': contextKey,
        'initial_content': initialContent,
        'messages_json': '[]',
        'updated_at': now,
      });
    } else {
      await db.update(
        'ai_followups',
        {'initial_content': initialContent, 'updated_at': now},
        where: 'context_key = ?',
        whereArgs: [contextKey],
      );
    }
  }

  Future<void> saveAiFollowupMessages(String contextKey, List<Map<String, String>> messages) async {
    final db = await _db;
    final now = DateTime.now().toUtc().toIso8601String();
    final json = jsonEncode(messages);
    final rows = await db.query('ai_followups',
        where: 'context_key = ?', whereArgs: [contextKey], limit: 1);
    if (rows.isEmpty) {
      await db.insert('ai_followups', {
        'context_key': contextKey,
        'initial_content': null,
        'messages_json': json,
        'updated_at': now,
      });
    } else {
      await db.update(
        'ai_followups',
        {'messages_json': json, 'updated_at': now},
        where: 'context_key = ?',
        whereArgs: [contextKey],
      );
    }
  }

  // ---- AI 问答会话 ----------------------------------------------------------
  Future<int> createAiChat(String subject, {String? title}) async {
    final db = await _db;
    final now = DateTime.now().toUtc().toIso8601String();
    return db.insert('ai_chats', {
      'subject': subject,
      'title': title,
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<List<Map<String, Object?>>> getAiChats() async {
    final db = await _db;
    final rows = await db.query('ai_chats', orderBy: 'updated_at DESC, id DESC');
    return rows.map((r) => Map<String, Object?>.from(r)).toList();
  }

  Future<List<Map<String, Object?>>> getAiChatMessages(int chatId) async {
    final db = await _db;
    final rows = await db.query('ai_chat_messages',
        where: 'chat_id = ?', whereArgs: [chatId], orderBy: 'id ASC');
    return rows.map((r) => Map<String, Object?>.from(r)).toList();
  }

  Future<void> addAiChatMessage(int chatId, String role, String content) async {
    final db = await _db;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert('ai_chat_messages', {
      'chat_id': chatId,
      'role': role,
      'content': content,
      'created_at': now,
    });
    final chatRows = await db.query('ai_chats',
        columns: ['title'], where: 'id = ?', whereArgs: [chatId], limit: 1);
    String? title = chatRows.isEmpty ? null : chatRows.first['title'] as String?;
    if (role == 'user' && (title == null || title.trim().isEmpty)) {
      final t = content.trim().replaceAll(RegExp(r'\s+'), ' ');
      title = t.length > 32 ? '${t.substring(0, 32)}…' : t;
    }
    await db.update(
      'ai_chats',
      {'title': title, 'updated_at': now},
      where: 'id = ?',
      whereArgs: [chatId],
    );
  }

  Future<void> deleteAiChat(int chatId) async {
    final db = await _db;
    await db.delete('ai_chat_messages', where: 'chat_id = ?', whereArgs: [chatId]);
    await db.delete('ai_chats', where: 'id = ?', whereArgs: [chatId]);
  }

  // ---- AI 出题（独立表，不进入正式题库/试卷） ---------------------------------
  Future<void> saveAiQuestionBatch({
    required String batchId,
    required String subject,
    required String type,
    required int count,
    required String difficulty,
    required List<Question> questions,
  }) async {
    final db = await _db;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      await txn.insert(
        'ai_question_batches',
        {
          'id': batchId,
          'subject': subject,
          'type': type,
          'count': count,
          'difficulty': difficulty,
          'created_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      final batch = txn.batch();
      for (var i = 0; i < questions.length; i++) {
        final q = questions[i];
        batch.insert(
          'ai_generated_questions',
          {
            'id': q.id,
            'subject': q.subject,
            'paper_id': q.paperId,
            'paper_name': q.paperName,
            'paper_order': i + 1,
            'type': q.type,
            'type_label': q.typeLabel,
            'stem': q.stem,
            'material': q.material,
            'options_json': jsonEncode(q.options.map((o) => {'key': o.key, 'text': o.text}).toList()),
            'answer': q.answer,
            'accepted_answers_json': jsonEncode(q.acceptedAnswers),
            'explanation': q.explanation,
            'image_path': q.imagePath,
            'image_paths_json': jsonEncode(q.imagePaths),
            'chapter': q.chapter,
            'topic': q.topic,
            'points': q.points,
            'answer_type': q.answerType,
            'grading_mode': q.gradingMode,
            'is_auto_gradable': q.isAutoGradable ? 1 : 0,
            'is_original': 0,
            'supplement_note': q.supplementNote,
            'confidence': q.confidence,
            'note': q.note,
            'source': q.source,
            'year': q.year,
            'source_url': q.sourceUrl,
            'content_hash': null,
            'bank_visible': 0,
            'batch_id': batchId,
            'difficulty': difficulty,
            'created_at': now,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<Map<String, Object?>>> getAiQuestionBatches() async {
    final db = await _db;
    final rows = await db.query('ai_question_batches', orderBy: 'created_at DESC');
    return rows.map((r) => Map<String, Object?>.from(r)).toList();
  }

  Future<List<Question>> getAiQuestionsByBatch(String batchId) async {
    final db = await _db;
    final rows = await db.query('ai_generated_questions',
        where: 'batch_id = ?', whereArgs: [batchId], orderBy: 'paper_order ASC');
    return rows.map(Question.fromMap).toList();
  }

  Future<List<Question>> _getAiQuestionsForState({
    String? subject,
    String? type,
    required bool wrongOnly,
  }) async {
    final db = await _db;
    final where = <String>['1 = 1'];
    final args = <Object?>[];
    if (subject != null) {
      where.add('a.subject = ?');
      args.add(subject);
    }
    if (type != null) {
      where.add('a.type = ?');
      args.add(type);
    }
    where.add(wrongOnly ? 's.is_wrong_active = 1' : 's.is_favorite = 1');
    final rows = await db.rawQuery(
      'SELECT a.* FROM ai_generated_questions a '
      'JOIN user_question_state s ON s.question_id = a.id '
      'WHERE ${where.join(' AND ')} ORDER BY s.updated_at DESC',
      args,
    );
    return rows.map(Question.fromMap).toList();
  }

  // ---- 错题分析需要的最近一次错误答案 ----------------------------------------
  Future<Map<String, String>> getLatestWrongAnswers(List<String> questionIds) async {
    if (questionIds.isEmpty) return {};
    final db = await _db;
    final out = <String, String>{};
    for (var i = 0; i < questionIds.length; i += 400) {
      final subset = questionIds.sublist(i, i + 400 > questionIds.length ? questionIds.length : i + 400);
      final marks = List.filled(subset.length, '?').join(',');
      final rows = await db.rawQuery(
        'SELECT question_id, user_answer FROM answer_logs '
        'WHERE is_correct = 0 AND question_id IN ($marks) ORDER BY answered_at DESC, id DESC',
        subset,
      );
      for (final r in rows) {
        final id = r['question_id'] as String;
        out.putIfAbsent(id, () => (r['user_answer'] as String?) ?? '');
      }
    }
    return out;
  }

  // ---- 今日统计（按作答次数，昨日同口径） -------------------------------------
  Future<Map<String, Object?>> getTodayStats() async {
    final db = await _db;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final start = yesterday.toUtc().toIso8601String();
    final end = today.add(const Duration(days: 1)).toUtc().toIso8601String();
    final rows = await db.rawQuery(
      'SELECT answered_at, is_correct FROM answer_logs WHERE answered_at >= ? AND answered_at < ?',
      [start, end],
    );
    var tTotal = 0, tCorrect = 0, yTotal = 0, yCorrect = 0;
    for (final r in rows) {
      final raw = r['answered_at'] as String?;
      if (raw == null) continue;
      DateTime? dt;
      try {
        dt = DateTime.parse(raw).toLocal();
      } catch (_) {
        continue;
      }
      final isToday = dt.year == today.year && dt.month == today.month && dt.day == today.day;
      final good = ((r['is_correct'] as num?)?.toInt() ?? 0) == 1;
      if (isToday) {
        tTotal++;
        if (good) tCorrect++;
      } else {
        yTotal++;
        if (good) yCorrect++;
      }
    }
    return {
      'todayTotal': tTotal,
      'todayCorrect': tCorrect,
      'todayAccuracy': tTotal == 0 ? null : tCorrect / tTotal,
      'yesterdayTotal': yTotal,
      'yesterdayCorrect': yCorrect,
      'yesterdayAccuracy': yTotal == 0 ? null : yCorrect / yTotal,
    };
  }

  Future<List<Map<String, Object?>>> getRecentDailyStats({int days = 7}) async {
    final db = await _db;
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).subtract(Duration(days: days - 1));
    final rows = await db.rawQuery(
      'SELECT answered_at, is_correct FROM answer_logs WHERE answered_at >= ?',
      [start.toUtc().toIso8601String()],
    );
    final buckets = <String, List<int>>{};
    for (final r in rows) {
      final raw = r['answered_at'] as String?;
      if (raw == null) continue;
      DateTime? dt;
      try {
        dt = DateTime.parse(raw).toLocal();
      } catch (_) {
        continue;
      }
      final key = '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
      final b = buckets.putIfAbsent(key, () => [0, 0]);
      b[0]++;
      if (((r['is_correct'] as num?)?.toInt() ?? 0) == 1) b[1]++;
    }
    final keys = buckets.keys.toList()..sort();
    return [
      for (final k in keys)
        {
          'date': k,
          'total': buckets[k]![0],
          'correct': buckets[k]![1],
          'accuracy': buckets[k]![0] == 0 ? null : buckets[k]![1] / buckets[k]![0],
        }
    ];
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
  final List<Question>? fixedQuestions;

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
    this.fixedQuestions,
  });

  Future<void> start() async {
    loading = true;
    finished = false;
    notifyListeners();
    List<Question> base;
    if (fixedQuestions != null) {
      base = List<Question>.from(fixedQuestions!);
    } else if (mode == 'wrong') {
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
    if (fixedQuestions != null) {
      queue = List<Question>.from(fixedQuestions!);
    } else if (mode == 'unseen') {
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
