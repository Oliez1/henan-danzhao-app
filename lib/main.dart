import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core.dart';
import 'scratchpad.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  final appState = AppState();
  await appState.load();
  await DatabaseHelper.instance.database;
  runApp(
    MultiProvider(
      providers: [ChangeNotifierProvider<AppState>.value(value: appState)],
      child: const DanzhaoApp(),
    ),
  );
}

class DanzhaoApp extends StatelessWidget {
  const DanzhaoApp({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return MaterialApp(
      title: '河南单招刷题',
      debugShowCheckedModeBanner: false,
      theme: _appTheme(false),
      darkTheme: _appTheme(true),
      themeMode: app.darkMode ? ThemeMode.dark : ThemeMode.light,
      home: const HomeShell(),
    );
  }
}

ThemeData _appTheme(bool dark) {
  const primary = Color(0xFF2563EB);
  final scheme = ColorScheme.fromSeed(
    seedColor: primary,
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: primary,
    secondary: const Color(0xFF06B6D4),
    tertiary: const Color(0xFFF59E0B),
  );
  final bg = dark ? const Color(0xFF0B1220) : const Color(0xFFF3F6FB);
  final card = dark ? const Color(0xFF111A2E) : Colors.white;
  final border = dark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);
  final text = dark ? Colors.white : const Color(0xFF0F172A);
  final muted = dark ? Colors.white60 : const Color(0xFF64748B);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: text,
        fontSize: 22,
        fontWeight: FontWeight.w800,
      ),
    ),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: border),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      indicatorColor: primary.withOpacity(0.12),
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? primary : muted,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: primary, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        side: BorderSide(color: border),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      labelStyle: const TextStyle(fontSize: 12),
    ),
    dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
  );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  final _titles = const ['刷题', '复习', '试卷', '选择', '我'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_index]),
        actions: [
          IconButton(
            tooltip: '设置',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
              );
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: const [
          PracticeTab(),
          ReviewTab(),
          PapersTab(),
          SelectTab(),
          MeTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.edit_note), label: '刷题'),
          NavigationDestination(icon: Icon(Icons.event_repeat), label: '复习'),
          NavigationDestination(icon: Icon(Icons.description_outlined), label: '试卷'),
          NavigationDestination(icon: Icon(Icons.tune), label: '选择'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: '我'),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 通用小组件
// ---------------------------------------------------------------------------
String modeLabel(String mode) {
  switch (mode) {
    case 'review':
      return '今日复习';
    case 'wrong':
      return '错题重做';
    case 'favorite':
      return '收藏练习';
    case 'unseen':
      return '只练没做过';
    case 'select':
      return '筛选练习';
    default:
      return '随机刷题';
  }
}

String typeLabelOf(String type) {
  switch (type) {
    case 'single':
      return '单选';
    case 'multiple':
      return '多选';
    case 'judge':
      return '判断';
    case 'fill':
      return '填空';
    case 'solve':
      return '解答';
    case 'short':
      return '简答';
    case 'essay':
      return '作文';
    default:
      return type;
  }
}

String formatDate(dynamic value) {
  if (value == null) return '';
  final d = DateTime.tryParse(value.toString());
  if (d == null) return value.toString();
  final local = d.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)} ${two(local.hour)}:${two(local.minute)}';
}

String formatScore(num? value) {
  if (value == null) return '0';
  if (value is int) return '$value';
  if ((value - value.round()).abs() < 0.001) return '${value.round()}';
  return value.toStringAsFixed(1);
}

/// 只用于显示排版：按原段落分段；超长段落在句号/问号处拆开，不删改原文。
List<String> _materialParagraphs(String text) {
  final normalized = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();
  if (normalized.isEmpty) return [];
  final blocks = normalized
      .split(RegExp(r'\n\s*\n'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  final result = <String>[];
  for (final block in blocks) {
    final clean = block.replaceAll(RegExp(r'\n+'), ' ').trim();
    if (clean.length <= 240) {
      result.add(clean);
      continue;
    }
    final sentences = RegExp(r'[^。！？!?；;]+[。！？!?；;]?')
        .allMatches(clean)
        .map((m) => m.group(0)!.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (sentences.length <= 1) {
      result.add(clean);
      continue;
    }
    var current = '';
    for (final sentence in sentences) {
      if (current.isNotEmpty && current.length + sentence.length > 240) {
        result.add(current);
        current = '';
      }
      current += sentence;
    }
    if (current.isNotEmpty) result.add(current);
  }
  return result;
}

class QuestionHeader extends StatelessWidget {
  final Question question;
  final VoidCallback? onScratch;
  const QuestionHeader({super.key, required this.question, this.onScratch});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            Chip(
              label: Text(question.subject, style: const TextStyle(fontSize: 12)),
              visualDensity: VisualDensity.compact,
            ),
            Chip(
              label: Text(question.typeLabel.isEmpty ? typeLabelOf(question.type) : question.typeLabel,
                  style: const TextStyle(fontSize: 12)),
              visualDensity: VisualDensity.compact,
            ),
            Chip(
              label: Text('${question.points} 分', style: const TextStyle(fontSize: 12)),
              visualDensity: VisualDensity.compact,
            ),
            if (!question.isOriginal)
              Chip(
                label: const Text('补充题（非原题）', style: TextStyle(fontSize: 12)),
                backgroundColor: color.tertiaryContainer,
                visualDensity: VisualDensity.compact,
              ),
            if (onScratch != null)
              ActionChip(
                avatar: const Icon(Icons.edit_note_rounded, size: 16),
                label: const Text('草稿', style: TextStyle(fontSize: 12)),
                visualDensity: VisualDensity.compact,
                onPressed: onScratch,
              ),
          ],
        ),
        if (!question.isOriginal && question.supplementNote != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              question.supplementNote!,
              style: TextStyle(fontSize: 12, color: color.error),
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class QuestionBody extends StatelessWidget {
  final Question question;
  final List<QuestionOption> options;
  final String? selectedAnswer;
  final bool showFeedback;
  final bool? correct;
  final bool enabled;
  final void Function(String key)? onOptionTap;
  final void Function(String text)? onTextChanged;

  const QuestionBody({
    super.key,
    required this.question,
    required this.options,
    this.selectedAnswer,
    this.showFeedback = false,
    this.correct,
    this.enabled = true,
    this.onOptionTap,
    this.onTextChanged,
  });

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    final selected = (selectedAnswer ?? '').toUpperCase();
    final answer = question.answer.toUpperCase();
    final selectedLetters = selected.replaceAll(RegExp(r'[^A-Z]'), '').split('')..sort();
    final answerLetters = answer.replaceAll(RegExp(r'[^A-Z]'), '').split('')..sort();
    final materialParagraphs = question.material == null ? <String>[] : _materialParagraphs(question.material!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (materialParagraphs.isNotEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: color.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < materialParagraphs.length; i++)
                  Padding(
                    padding: EdgeInsets.only(bottom: i == materialParagraphs.length - 1 ? 0 : 12),
                    child: SelectableText(
                      materialParagraphs[i],
                      style: const TextStyle(fontSize: 17, height: 1.9, letterSpacing: 0.2),
                    ),
                  ),
              ],
            ),
          ),
        if (question.imagePaths.isNotEmpty)
          Column(
            children: question.imagePaths.map((path) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/$path',
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Container(
                      padding: const EdgeInsets.all(12),
                      color: color.surfaceContainerHighest,
                      child: const Text('配图加载失败'),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        Text(
          '${question.paperOrder}. ${question.stem}',
          style: const TextStyle(fontSize: 18.5, height: 1.75, fontWeight: FontWeight.w600, letterSpacing: 0.2),
        ),
        const SizedBox(height: 12),
        if (question.isChoice)
          Column(
            children: options.map((opt) {
              final isSelected = selectedLetters.contains(opt.key);
              final isCorrect = answerLetters.contains(opt.key);
              Color? bg;
              if (showFeedback) {
                if (isCorrect) {
                  bg = color.primaryContainer;
                } else if (isSelected && !isCorrect) {
                  bg = color.errorContainer;
                }
              } else if (isSelected) {
                bg = color.primaryContainer;
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Material(
                  color: bg ?? color.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: enabled && onOptionTap != null ? () => onOptionTap!(opt.key) : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            question.isMultiple
                                ? (isSelected ? Icons.check_box : Icons.check_box_outline_blank)
                                : (isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked),
                            size: 24,
                            color: color.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${opt.key}. ${opt.text}',
                              style: const TextStyle(fontSize: 17.5, height: 1.65, letterSpacing: 0.15),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          )
        else
          TextFormField(
            key: ValueKey('text_${question.id}'),
            initialValue: selectedAnswer ?? '',
            enabled: enabled,
            maxLines: question.type == 'fill' ? 1 : 6,
            minLines: question.type == 'fill' ? 1 : 4,
            onChanged: onTextChanged,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              hintText: question.type == 'fill' ? '请输入答案' : '请输入你的答案，提交后由 AI 判分',
            ),
          ),
      ],
    );
  }
}

class FeedbackCard extends StatelessWidget {
  final Question question;
  final bool? correct;
  final String? aiFeedback;
  final String? userAnswer;

  const FeedbackCard({
    super.key,
    required this.question,
    required this.correct,
    this.aiFeedback,
    this.userAnswer,
  });

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    final isCorrect = correct == true;
    final bg = correct == null
        ? color.surfaceContainerHighest
        : (isCorrect ? color.primaryContainer : color.errorContainer);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            correct == null
                ? '未自动判分'
                : (isCorrect ? '回答正确' : '回答错误'),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
              color: isCorrect ? color.onPrimaryContainer : color.onErrorContainer,
            ),
          ),
          const SizedBox(height: 8),
          SelectableText('正确答案：${question.answer}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          if (question.answerType == 'reference') ...[
            const SizedBox(height: 4),
            const Text('（参考答案，主观题言之有理即可）', style: TextStyle(fontSize: 12)),
          ],
          if (aiFeedback != null && aiFeedback!.isNotEmpty) ...[
            const SizedBox(height: 8),
            SelectableText('AI 评语：$aiFeedback', style: const TextStyle(fontSize: 14)),
          ],
          if (question.explanation.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text('解析', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            const SizedBox(height: 4),
            SelectableText(question.explanation, style: const TextStyle(fontSize: 15, height: 1.5)),
          ],
          if (question.note != null && question.note!.isNotEmpty) ...[
            const SizedBox(height: 8),
            SelectableText('题目说明：${question.note}', style: const TextStyle(fontSize: 13)),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// AI 讲解弹窗
// ---------------------------------------------------------------------------
class AiExplanationSheet extends StatefulWidget {
  final Question question;
  final AppState app;
  const AiExplanationSheet({super.key, required this.question, required this.app});

  @override
  State<AiExplanationSheet> createState() => _AiExplanationSheetState();
}

class _AiExplanationSheetState extends State<AiExplanationSheet> {
  final _buffer = StringBuffer();
  StreamSubscription<String>? _sub;
  String? _error;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _sub = AiService(widget.app).explain(widget.question).listen(
      (chunk) {
        if (!mounted) return;
        setState(() => _buffer.write(chunk));
      },
      onError: (e) {
        if (!mounted) return;
        setState(() => _error = e.toString());
      },
      onDone: () {
        if (!mounted) return;
        setState(() => _done = true);
      },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _buffer.toString();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 12,
          bottom: MediaQuery.of(context).viewInsets.bottom + 12,
        ),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.68,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('AI 讲解', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
                  if (!_done && _error == null) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                ],
              ),
              const Divider(),
              Expanded(
                child: SingleChildScrollView(
                  child: _error != null
                      ? SelectableText('讲解失败：$_error', style: TextStyle(color: Theme.of(context).colorScheme.error))
                      : text.isEmpty
                          ? const Center(child: Text('正在生成讲解...'))
                          : SelectableText(text, style: const TextStyle(fontSize: 16, height: 1.6)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void showAiExplanation(BuildContext context, Question question, AppState app) {
  if (!app.aiConfigured) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('未配置 AI。请到“我 → 设置”填写 Base URL、API Key 和模型名。')),
    );
    return;
  }
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => AiExplanationSheet(question: question, app: app),
  );
}

// ---------------------------------------------------------------------------
// Tab 1：刷题
// ---------------------------------------------------------------------------
class PracticeTab extends StatefulWidget {
  const PracticeTab({super.key});

  @override
  State<PracticeTab> createState() => _PracticeTabState();
}

class _PracticeTabState extends State<PracticeTab> {
  final _repo = QuestionRepository();
  String _subject = '职测';
  bool _loading = true;
  int _total = 0;
  int _seen = 0;
  int _due = 0;
  int _wrong = 0;
  int _favorite = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final qs = await _repo.getQuestions(subject: _subject);
    final states = await _repo.getAllStates();
    final now = DateTime.now().toUtc();
    var seen = 0, due = 0, wrong = 0, favorite = 0;
    for (final q in qs) {
      final s = states[q.id];
      final sc = (s?['seen_count'] as num?)?.toInt() ?? 0;
      if (sc > 0) seen++;
      final nr = s?['next_review_at'] as String?;
      if (sc > 0 && nr != null && DateTime.tryParse(nr)?.isBefore(now) == true) due++;
      if (((s?['is_wrong_active'] as num?)?.toInt() ?? 0) == 1) wrong++;
      if (((s?['is_favorite'] as num?)?.toInt() ?? 0) == 1) favorite++;
    }
    if (!mounted) return;
    setState(() {
      _total = qs.length;
      _seen = seen;
      _due = due;
      _wrong = wrong;
      _favorite = favorite;
      _loading = false;
    });
  }

  Future<void> _start(String mode) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PracticeScreen(mode: mode, subject: _subject),
      ),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pct = _total == 0 ? 0.0 : _seen / _total;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        _heroCard(theme, pct),
        const SizedBox(height: 16),
        _subjectSelector(theme),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: _statTile(theme, Icons.error_outline_rounded, '错题', '$_wrong', const Color(0xFFEF4444))),
            const SizedBox(width: 10),
            Expanded(child: _statTile(theme, Icons.star_border_rounded, '收藏', '$_favorite', const Color(0xFFF59E0B))),
            const SizedBox(width: 10),
            Expanded(child: _statTile(theme, Icons.event_available_rounded, '今日到期', '$_due', const Color(0xFF8B5CF6))),
          ],
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Text('开始练习', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: theme.colorScheme.onSurface)),
            const Spacer(),
            Text('共 $_total 题', style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
        const SizedBox(height: 10),
        if (_loading)
          const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
        else
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.08,
            children: [
              _modeCard(theme, '随机刷题', '到期优先，再随机抽题', Icons.shuffle_rounded, const Color(0xFF2563EB), () => _start('random')),
              _modeCard(theme, '今日复习', '到期 $_due 题', Icons.event_repeat_rounded, const Color(0xFF8B5CF6), () => _start('review')),
              _modeCard(theme, '只练错题', '错题 $_wrong 题', Icons.error_outline_rounded, const Color(0xFFEF4444), () => _start('wrong')),
              _modeCard(theme, '只练收藏', '收藏 $_favorite 题', Icons.star_border_rounded, const Color(0xFFF59E0B), () => _start('favorite')),
              _modeCard(theme, '只练没做过', '未做题优先', Icons.fiber_new_outlined, const Color(0xFF06B6D4), () => _start('unseen')),
              _modeCard(theme, '复习规则', '1 / 3 / 7 / 15 / 30 天', Icons.schedule_rounded, const Color(0xFF0EA5E9), () => _showReviewRule(context)),
            ],
          ),
        const SizedBox(height: 16),
        _reviewBanner(theme),
      ],
    );
  }

  Widget _heroCard(ThemeData theme, double pct) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1D4ED8), Color(0xFF06B6D4)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2563EB).withOpacity(0.25),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -36,
            top: -46,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.10), shape: BoxShape.circle),
            ),
          ),
          Positioned(
            right: 46,
            bottom: -60,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.08), shape: BoxShape.circle),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        '河南单招 · 离线题库',
                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const Spacer(),
                    const Icon(Icons.auto_awesome, color: Colors.white70, size: 20),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  '今天也要\n稳稳上岸',
                  style: TextStyle(color: Colors.white, fontSize: 26, height: 1.2, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    SizedBox(
                      width: 64,
                      height: 64,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CircularProgressIndicator(
                            value: pct,
                            strokeWidth: 7,
                            backgroundColor: Colors.white24,
                            color: Colors.white,
                          ),
                          Text(
                            '${(pct * 100).round()}%',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '已做 $_seen / $_total 题',
                            style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '今日到期 $_due 题 · 错题 $_wrong 道',
                            style: const TextStyle(color: Colors.white70, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _subjectSelector(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant.withOpacity(0.5)),
      ),
      child: Row(
        children: ['职测', '语文', '数学', '英语'].map((s) {
          final selected = _subject == s;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() => _subject = s);
                _load();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: selected ? theme.colorScheme.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: theme.colorScheme.primary.withOpacity(0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: Text(
                    s,
                    style: TextStyle(
                      color: selected ? Colors.white : theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _statTile(ThemeData theme, IconData icon, String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.colorScheme.outlineVariant.withOpacity(0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: theme.colorScheme.onSurface)),
          Text(label, style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _modeCard(ThemeData theme, String title, String subtitle, IconData icon, Color color, VoidCallback? onTap) {
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: theme.colorScheme.outlineVariant.withOpacity(0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(14)),
                    child: Icon(icon, color: color, size: 24),
                  ),
                  const Spacer(),
                  Icon(Icons.arrow_forward_ios_rounded, size: 14, color: theme.colorScheme.onSurfaceVariant),
                ],
              ),
              const Spacer(),
              Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: theme.colorScheme.onSurface)),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _reviewBanner(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2563EB).withOpacity(theme.brightness == Brightness.dark ? 0.18 : 0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF2563EB).withOpacity(0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.schedule_rounded, color: Color(0xFF2563EB), size: 20),
              const SizedBox(width: 8),
              Text('艾宾浩斯复习节奏', style: TextStyle(fontWeight: FontWeight.w800, color: theme.colorScheme.onSurface)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [1, 3, 7, 15, 30].map((d) {
              return Expanded(
                child: Column(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(color: Color(0xFF2563EB), shape: BoxShape.circle),
                    ),
                    const SizedBox(height: 4),
                    Text('${d}天', style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Text(
            '答对按间隔递进；答错回到第 1 天。做题时会优先出今天到期的题。',
            style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  void _showReviewRule(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('艾宾浩斯复习规则'),
        content: const Text(
          '答对：下次复习间隔按 1、3、7、15、30 天递进。\n'
          '答错：回到第 1 天重新计时，并自动收入错题本。\n\n'
          '做题时优先出今天到期的题，到期题做完后再随机出新题。',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('知道了')),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 刷题页面
// ---------------------------------------------------------------------------
class PracticeScreen extends StatefulWidget {
  final String mode;
  final String? subject;
  final String? paperId;
  final String? type;
  const PracticeScreen({super.key, this.mode = 'random', this.subject, this.paperId, this.type});

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  late final PracticeController _controller;
  String? _selected;
  final _textController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller = PracticeController(
      repo: QuestionRepository(),
      app: context.read<AppState>(),
      mode: widget.mode,
      subject: widget.subject,
      paperId: widget.paperId,
      type: widget.type,
    );
    _controller.start();
  }

  @override
  void dispose() {
    _controller.dispose();
    _textController.dispose();
    super.dispose();
  }

  void _onOptionTap(String key) {
    final q = _controller.current;
    if (q == null) return;
    if (q.isMultiple) {
      setState(() {
        final set = (_selected ?? '').toUpperCase().replaceAll(RegExp(r'[^A-Z]'), '').split('').toSet();
        if (set.contains(key)) {
          set.remove(key);
        } else {
          set.add(key);
        }
        final list = set.toList()..sort();
        _selected = list.join();
      });
    } else {
      setState(() => _selected = key);
      _controller.submitAnswer(key);
    }
  }

  void _submitText() {
    final q = _controller.current;
    if (q == null || _controller.answered || _controller.aiLoading) return;
    _controller.submitAnswer(_textController.text);
  }

  void _next() {
    _controller.next();
    setState(() {
      _selected = null;
      _textController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    return ChangeNotifierProvider<PracticeController>.value(
      value: _controller,
      child: Consumer<PracticeController>(
        builder: (context, c, _) {
          final q = c.current;
          final title = '${modeLabel(widget.mode)}${widget.subject == null ? '' : ' · ${widget.subject}'}';
          return Scaffold(
            appBar: AppBar(
              title: Text(title, overflow: TextOverflow.ellipsis),
              actions: [
                if (q != null)
                  IconButton(
                    tooltip: '收藏',
                    icon: Icon(c.currentFavorite ? Icons.star : Icons.star_border),
                    onPressed: () => c.toggleFavorite(),
                  ),
              ],
            ),
            body: c.loading
                ? const Center(child: CircularProgressIndicator())
                : c.finished || q == null
                    ? _buildFinish(context, c)
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          LinearProgressIndicator(
                            value: c.queue.isEmpty ? 0 : (c.index + 1) / c.queue.length,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '第 ${c.index + 1} / ${c.queue.length} 题 · 已答 ${c.answeredCount} 题',
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              Text(q.paperName, style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: Theme.of(context).colorScheme.outlineVariant.withOpacity(0.5),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                QuestionHeader(question: q, onScratch: () => showScratchpadSheet(context, q.id)),
                                QuestionBody(
                                  question: q,
                                  options: c.displayOptions,
                                  selectedAnswer: c.answered ? c.lastUserAnswer : (q.isChoice ? _selected : _textController.text),
                                  showFeedback: c.answered,
                                  correct: c.lastCorrect,
                                  enabled: !c.answered && !c.aiLoading,
                                  onOptionTap: q.isMultiple ? _onOptionTap : _onOptionTap,
                                  onTextChanged: (v) {
                                    if (q.type == 'fill' || q.isSubjective) _textController.text = v;
                                  },
                                ),
                              ],
                            ),
                          ),
                          if (q.isMultiple && !c.answered)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: SizedBox(
                                width: double.infinity,
                                child: FilledButton(
                                  onPressed: _selected == null ? null : () => c.submitAnswer(_selected!),
                                  child: const Text('提交答案'),
                                ),
                              ),
                            ),
                          if (!q.isChoice && !c.answered)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: SizedBox(
                                width: double.infinity,
                                child: FilledButton(
                                  onPressed: c.aiLoading ? null : _submitText,
                                  child: Text(q.isSubjective ? (app.aiConfigured ? '提交并由 AI 判分' : '提交（未配置 AI 时自评）') : '提交答案'),
                                ),
                              ),
                            ),
                          if (c.aiLoading)
                            const Padding(
                              padding: EdgeInsets.only(top: 12),
                              child: Center(child: CircularProgressIndicator()),
                            ),
                          if (c.awaitingSelfAssessment)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Text('未配置 AI，请对照参考答案自评：'),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: FilledButton(
                                          onPressed: () => c.selfAssess(true),
                                          child: const Text('我答对了'),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: () => c.selfAssess(false),
                                          child: const Text('我答错了'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          if (c.answered) ...[
                            FeedbackCard(
                              question: q,
                              correct: c.lastCorrect,
                              aiFeedback: c.aiFeedback,
                              userAnswer: c.lastUserAnswer,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => showAiExplanation(context, q, app),
                                    icon: const Icon(Icons.auto_awesome),
                                    label: const Text('AI 讲解'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: _next,
                                    child: Text(c.index + 1 >= c.queue.length ? '完成' : '下一题'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
          );
        },
      ),
    );
  }

  Widget _buildFinish(BuildContext context, PracticeController c) {
    final accuracy = c.answeredCount == 0 ? 0.0 : c.correctCount / c.answeredCount;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.celebration, size: 56),
            const SizedBox(height: 12),
            const Text('这一组完成啦', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('已答 ${c.answeredCount} 题 · 答对 ${c.correctCount} 题 · 正确率 ${(accuracy * 100).toStringAsFixed(1)}%'),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  c.start();
                  setState(() {
                    _selected = null;
                    _textController.clear();
                  });
                },
                child: const Text('再来一组'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('返回'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tab 2：艾宾浩斯复习
// ---------------------------------------------------------------------------
class ReviewTab extends StatefulWidget {
  const ReviewTab({super.key});

  @override
  State<ReviewTab> createState() => _ReviewTabState();
}

class _ReviewTabState extends State<ReviewTab> {
  final _repo = QuestionRepository();
  bool _loading = true;
  int _due = 0;
  final Map<String, int> _bySubject = {'语文': 0, '数学': 0, '职测': 0, '英语': 0};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final due = await _repo.getDueCount();
    final map = <String, int>{};
    for (final s in ['语文', '数学', '职测', '英语']) {
      map[s] = await _repo.getDueCount(subject: s);
    }
    if (!mounted) return;
    setState(() {
      _due = due;
      _bySubject
        ..clear()
        ..addAll(map);
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF7C3AED), Color(0xFF4F46E5)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF4F46E5).withOpacity(0.25),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        '艾宾浩斯复习',
                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text('今天到期', style: TextStyle(color: Colors.white70, fontSize: 13)),
                    const SizedBox(height: 2),
                    Text(
                      _loading ? '...' : '$_due 题',
                      style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    const Text('到期题优先，再做新题', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.16), shape: BoxShape.circle),
                child: const Icon(Icons.event_available_rounded, color: Colors.white, size: 36),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.timeline_rounded, size: 20, color: Color(0xFF7C3AED)),
                    SizedBox(width: 8),
                    Text('复习间隔', style: TextStyle(fontWeight: FontWeight.w800)),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [1, 3, 7, 15, 30].map((d) {
                    return Expanded(
                      child: Column(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: const BoxDecoration(color: Color(0xFF7C3AED), shape: BoxShape.circle),
                          ),
                          const SizedBox(height: 6),
                          Text('$d 天', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                Text(
                  '答对按间隔递进；答错回到第 1 天，并记入错题本。',
                  style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: ['语文', '数学', '职测', '英语'].map((s) {
              final count = _bySubject[s] ?? 0;
              return ListTile(
                leading: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: _subjectColor(s).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.menu_book_rounded, color: _subjectColor(s), size: 20),
                ),
                title: Text(s, style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: Text(
                  '$count 题到期',
                  style: TextStyle(
                    color: count > 0 ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const PracticeScreen(mode: 'review')),
              );
              if (mounted) _load();
            },
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('开始今日复习'),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '复习时会先出今天到期的题；到期题做完后，再随机安排新题。',
          style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }

  Color _subjectColor(String s) {
    switch (s) {
      case '语文':
        return const Color(0xFFEF4444);
      case '数学':
        return const Color(0xFF2563EB);
      case '英语':
        return const Color(0xFF0891B2);
      default:
        return const Color(0xFF8B5CF6);
    }
  }
}

// ---------------------------------------------------------------------------
// Tab 3：试卷
// ---------------------------------------------------------------------------
class PapersTab extends StatefulWidget {
  const PapersTab({super.key});

  @override
  State<PapersTab> createState() => _PapersTabState();
}

class _PapersTabState extends State<PapersTab> {
  final _repo = QuestionRepository();
  bool _loading = true;
  List<Paper> _papers = [];
  final Map<String, int?> _best = {};
  final Map<String, bool> _active = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final papers = await _repo.getPapers();
    for (final p in papers) {
      _best[p.id] = await _repo.getBestScore(p.id);
      _active[p.id] = (await _repo.getActiveSession(p.id)) != null;
    }
    if (!mounted) return;
    setState(() {
      _papers = papers;
      _loading = false;
    });
  }

  Future<void> _open(Paper p) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PaperSessionScreen(paper: p)),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final groups = <String, List<Paper>>{};
    for (final p in _papers) {
      groups.putIfAbsent(p.subject, () => []).add(p);
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('按试卷整套练习。中途退出会自动保存，下次可继续。', style: TextStyle(fontSize: 13)),
        const SizedBox(height: 8),
        for (final entry in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Text(entry.key, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          ...entry.value.map((p) {
            final best = _best[p.id];
            final active = _active[p.id] ?? false;
            return Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _open(p),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(
                        '${p.year} 年 · ${p.includedQuestionCount} 题 · ${p.officialTotalScore} 分'
                        '${p.supplementCount > 0 ? ' · 含补充题 ${p.supplementCount} 道（非原题）' : ''}',
                        style: const TextStyle(fontSize: 13),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (active) const Chip(label: Text('有未完成进度', style: TextStyle(fontSize: 11)), visualDensity: VisualDensity.compact),
                          if (best != null) Chip(label: Text('最高 $best / ${p.officialTotalScore}', style: const TextStyle(fontSize: 11)), visualDensity: VisualDensity.compact),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}

class PaperSessionScreen extends StatefulWidget {
  final Paper paper;
  const PaperSessionScreen({super.key, required this.paper});

  @override
  State<PaperSessionScreen> createState() => _PaperSessionScreenState();
}

class _PaperSessionScreenState extends State<PaperSessionScreen> {
  late final PaperController _controller;

  @override
  void initState() {
    super.initState();
    _controller = PaperController(
      repo: QuestionRepository(),
      app: context.read<AppState>(),
      paper: widget.paper,
    );
    _controller.start();
  }

  @override
  void dispose() {
    _controller.save();
    _controller.dispose();
    super.dispose();
  }

  int _answeredCount() => _controller.answers.values.where((v) => v.trim().isNotEmpty).length;

  Future<void> _submit() async {
    final unanswered = _controller.questions.where((q) => (_controller.answers[q.id] ?? '').trim().isEmpty).length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('交卷确认'),
        content: Text(unanswered > 0 ? '还有 $unanswered 题未答，确定交卷吗？' : '已全部作答，确定交卷吗？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('交卷')),
        ],
      ),
    );
    if (ok != true) return;
    final result = await _controller.submit();
    if (!mounted || result == null) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => PaperResultScreen(result: result)),
    );
  }

  void _showAnswerCard() {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('答题卡', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  Text('已答 ${_answeredCount()} / 共 ${_controller.questions.length} 题',
                      style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  _legendItem(Theme.of(context).colorScheme.primary, '已答', filled: true),
                  _legendItem(Theme.of(context).colorScheme.outlineVariant, '未答'),
                  _legendItem(Colors.orange, '标记', star: true),
                  _legendItem(Theme.of(context).colorScheme.primary, '当前题', ring: true),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 330,
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 6,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                  ),
                  itemCount: _controller.questions.length,
                  itemBuilder: (_, i) {
                    final q = _controller.questions[i];
                    final answered = (_controller.answers[q.id] ?? '').trim().isNotEmpty;
                    final marked = _controller.marked.contains(q.id);
                    final isCurrent = i == _controller.index;
                    final color = Theme.of(context).colorScheme;
                    final bg = answered ? color.primary : (marked ? Colors.orange.withOpacity(0.18) : color.surface);
                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        _controller.goTo(i);
                        Navigator.pop(context);
                      },
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isCurrent
                                ? color.primary
                                : (marked ? Colors.orange : (answered ? Colors.transparent : color.outlineVariant)),
                            width: isCurrent ? 2.5 : 1.2,
                          ),
                          boxShadow: isCurrent
                              ? [BoxShadow(color: color.primary.withOpacity(0.35), blurRadius: 0, spreadRadius: 2)]
                              : null,
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Text(
                              '${i + 1}',
                              style: TextStyle(
                                color: answered ? Colors.white : color.onSurface,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (marked)
                              Positioned(
                                right: 4,
                                top: 3,
                                child: Icon(
                                  Icons.star_rounded,
                                  size: 13,
                                  color: answered ? Colors.white : Colors.orange.shade800,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _legendItem(Color color, String label, {bool filled = false, bool star = false, bool ring = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: filled ? color : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: color, width: ring ? 2.5 : 1.2),
          ),
          child: star ? Icon(Icons.star_rounded, size: 11, color: Colors.orange.shade800) : null,
        ),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<PaperController>.value(
      value: _controller,
      child: Consumer<PaperController>(
        builder: (context, c, _) {
          final q = c.current;
          return Scaffold(
            appBar: AppBar(
              title: Text(widget.paper.name, overflow: TextOverflow.ellipsis),
              actions: [
                IconButton(
                  tooltip: '标记',
                  icon: Icon(q != null && c.marked.contains(q.id) ? Icons.bookmark : Icons.bookmark_border),
                  onPressed: q == null ? null : c.toggleMark,
                ),
                TextButton(
                  onPressed: c.submitting ? null : _submit,
                  child: const Text('交卷'),
                ),
              ],
            ),
            body: c.loading
                ? const Center(child: CircularProgressIndicator())
                : c.submitting
                    ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [CircularProgressIndicator(), SizedBox(height: 12), Text('正在判分...')]))
                    : q == null
                        ? const Center(child: Text('试卷没有题目'))
                        : Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '已答 ${_answeredCount()} / 共 ${c.questions.length} 题',
                                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                                          ),
                                        ),
                                        Text(
                                          '第 ${c.index + 1} / ${c.questions.length} 题',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: (c.index + 1) / c.questions.length,
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        TextButton.icon(
                                          onPressed: _showAnswerCard,
                                          icon: const Icon(Icons.grid_view_rounded, size: 18),
                                          label: const Text('答题卡'),
                                        ),
                                        const Spacer(),
                                        if (c.marked.isNotEmpty)
                                          Text(
                                            '已标记 ${c.marked.length} 题',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: ListView(
                                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).colorScheme.surface,
                                        borderRadius: BorderRadius.circular(22),
                                        border: Border.all(
                                          color: Theme.of(context).colorScheme.outlineVariant.withOpacity(0.5),
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          QuestionHeader(question: q, onScratch: () => showScratchpadSheet(context, q.id)),
                                          QuestionBody(
                                            question: q,
                                            options: c.displayOptionsFor(q),
                                            selectedAnswer: c.answers[q.id],
                                            showFeedback: false,
                                            enabled: true,
                                            onOptionTap: q.isMultiple ? c.toggleMultiple : c.selectSingle,
                                            onTextChanged: c.setText,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton(
                                            onPressed: c.index == 0 ? null : () => c.goTo(c.index - 1),
                                            child: const Text('上一题'),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: FilledButton(
                                            onPressed: c.index + 1 >= c.questions.length ? null : () => c.goTo(c.index + 1),
                                            child: const Text('下一题'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
          );
        },
      ),
    );
  }
}

class PaperResultScreen extends StatefulWidget {
  final PaperResult result;
  const PaperResultScreen({super.key, required this.result});

  @override
  State<PaperResultScreen> createState() => _PaperResultScreenState();
}

class _PaperResultScreenState extends State<PaperResultScreen> {
  final _repo = QuestionRepository();
  late PaperResult _result;
  bool _grading = false;
  String? _aiMessage;

  @override
  void initState() {
    super.initState();
    _result = widget.result;
    _reload();
  }

  Future<void> _reload() async {
    final fresh = await _repo.loadPaperResult(_result.sessionId);
    if (mounted && fresh != null) setState(() => _result = fresh);
  }

  String _friendlyAiError(Object e) {
    final s = e.toString().replaceFirst('Exception: ', '');
    return s.isEmpty ? 'AI 批改失败，请稍后重试' : s;
  }

  Future<void> _gradeAi() async {
    if (_grading) return;
    final app = context.read<AppState>();
    if (!app.aiConfigured) {
      setState(() => _aiMessage = '未配置 AI API Key，请到「我 → 设置 → AI 服务」填写 Key 后再来批改。');
      return;
    }
    final subjective = _result.questions.where((q) => q.isAiSubjective).toList();
    if (subjective.isEmpty) return;
    setState(() {
      _grading = true;
      _aiMessage = null;
    });
    final ai = AiService(app);
    for (final q in subjective) {
      if (!mounted) break;
      final ua = _result.answers[q.id] ?? '';
      try {
        final g = await ai.gradeRubric(q, ua);
        await _repo.saveAiGrade(_result.sessionId, q.id, g, ua);
        if (q.points > 0 && g.score < q.points * 0.6) {
          await _repo.setWrongActive(q, true);
        }
        final fresh = await _repo.loadPaperResult(_result.sessionId);
        if (mounted && fresh != null) setState(() => _result = fresh);
      } catch (e) {
        final msg = _friendlyAiError(e);
        await _repo.saveAiError(_result.sessionId, q.id, msg, ua);
        final fresh = await _repo.loadPaperResult(_result.sessionId);
        if (mounted && fresh != null) setState(() => _result = fresh);
      }
      if (mounted) {
        await _repo.updateSessionScore(_result.sessionId, _result.score);
      }
    }
    if (mounted) setState(() => _grading = false);
  }

  Widget _pointBlock(String title, List<String> points) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          ...points.map((p) => Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('· '),
                    Expanded(child: Text(p, style: const TextStyle(fontSize: 13, height: 1.45))),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  Widget _aiQuestionCard(BuildContext context, Question q) {
    final grade = _result.aiGrades[q.id];
    final err = _result.aiErrors[q.id];
    final theme = Theme.of(context);
    final ua = _result.answers[q.id] ?? '';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${q.paperOrder}. ${q.stem}',
                maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (ua.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('我的答案：$ua',
                    maxLines: 4, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant)),
              ),
            const SizedBox(height: 8),
            if (grade != null) ...[
              Text('得分 ${formatScore(grade.score)} / ${formatScore(grade.maxScore)}',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: theme.colorScheme.primary)),
              if (grade.hitPoints.isNotEmpty) _pointBlock('命中得分点', grade.hitPoints),
              if (grade.missedPoints.isNotEmpty) _pointBlock('漏掉的点', grade.missedPoints),
              if (grade.issues.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('问题在哪：${grade.issues}', style: const TextStyle(fontSize: 13, height: 1.45)),
                ),
              if (grade.improvement.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('怎么改：${grade.improvement}', style: const TextStyle(fontSize: 13, height: 1.45)),
                ),
            ] else if (err != null)
              Text('待批改：$err', style: TextStyle(color: theme.colorScheme.error, fontSize: 13))
            else
              Text('待 AI 批改', style: TextStyle(color: theme.colorScheme.onSurfaceVariant, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final theme = Theme.of(context);
    final app = context.watch<AppState>();
    final subjective = result.questions.where((q) => q.isAiSubjective).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('试卷结果')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  Text(result.paper.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 12),
                  Text('${formatScore(result.score)} / ${result.totalScore}',
                      style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text('客观题 ${formatScore(result.objectiveScore)} / ${result.objectiveFullScore} 分 · 答对 ${result.objectiveCorrectCount} / ${result.objectiveCount} 题'),
                  if (result.hasSubjective) ...[
                    const SizedBox(height: 6),
                    Text(
                      '主观题 AI 得分 ${formatScore(result.subjectiveScore)} / ${result.subjectiveMaxScore} 分'
                      '${result.pendingCount > 0 ? ' · 还有 ${result.pendingCount} 题待批改' : ''}',
                    ),
                  ],
                  if (result.pendingCount > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        '主观题先显示为“待 AI 批改”，不按 0 分或错误处理。',
                        style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ),
                  if (_aiMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(_aiMessage!, style: TextStyle(fontSize: 12, color: theme.colorScheme.error)),
                    ),
                ],
              ),
            ),
          ),
          if (result.hasSubjective) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _grading ? null : _gradeAi,
              icon: _grading
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.auto_awesome),
              label: Text(_grading ? 'AI 批改中…' : (result.pendingCount > 0 ? 'AI 批改' : '重新批改')),
            ),
            if (!app.aiConfigured && result.pendingCount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('待批改：还没有配置 AI API Key，可稍后配置后再批改。',
                    style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant)),
              ),
            const SizedBox(height: 16),
            const Text('主观题 AI 批改', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            ...subjective.map((q) => _aiQuestionCard(context, q)),
          ],
          const SizedBox(height: 8),
          Text('本次错题（${result.wrongQuestions.length} 道）', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          if (result.wrongQuestions.isEmpty)
            const Padding(padding: EdgeInsets.all(16), child: Text('没有错题，太棒了！'))
          else
            ...result.wrongQuestions.map((q) => Card(
                  child: ExpansionTile(
                    title: Text(q.stem, maxLines: 3, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                      q.isAiSubjective
                          ? 'AI 得分：${formatScore(result.aiGrades[q.id]?.score)} / ${q.points} 分'
                          : '正确答案：${q.answer}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: FeedbackCard(question: q, correct: false),
                      ),
                    ],
                  ),
                )),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('返回'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tab 4：选择
// ---------------------------------------------------------------------------
class SelectTab extends StatefulWidget {
  const SelectTab({super.key});

  @override
  State<SelectTab> createState() => _SelectTabState();
}

class _SelectTabState extends State<SelectTab> {
  final _repo = QuestionRepository();
  List<Paper> _papers = [];
  String _subject = '全部';
  String _paperId = '全部';
  String _type = '全部';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final papers = await _repo.getPapers();
    if (!mounted) return;
    setState(() => _papers = papers);
  }

  @override
  Widget build(BuildContext context) {
    final subjects = ['全部', '语文', '数学', '职测', '英语'];
    final types = ['全部', '单选', '填空', '解答', '简答'];
    final typeKeys = {'单选': 'single', '填空': 'fill', '解答': 'solve', '简答': 'short'};
    final paperOptions = _subject == '全部'
        ? _papers
        : _papers.where((p) => p.subject == _subject).toList();
    if (_paperId != '全部' && !paperOptions.any((p) => p.id == _paperId)) {
      _paperId = '全部';
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('按科目、试卷、题型筛选题目来练。', style: TextStyle(fontSize: 13)),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _subject,
          decoration: const InputDecoration(labelText: '科目', border: OutlineInputBorder()),
          items: subjects.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
          onChanged: (v) => setState(() {
            _subject = v ?? '全部';
            _paperId = '全部';
          }),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _paperId,
          decoration: const InputDecoration(labelText: '试卷', border: OutlineInputBorder()),
          items: [
            const DropdownMenuItem(value: '全部', child: Text('全部')),
            ...paperOptions.map((p) => DropdownMenuItem(value: p.id, child: Text(p.name, overflow: TextOverflow.ellipsis))),
          ],
          onChanged: (v) => setState(() => _paperId = v ?? '全部'),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _type,
          decoration: const InputDecoration(labelText: '题型', border: OutlineInputBorder()),
          items: types.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
          onChanged: (v) => setState(() => _type = v ?? '全部'),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () {
            final subject = _subject == '全部' ? null : _subject;
            final paperId = _paperId == '全部' ? null : _paperId;
            final type = _type == '全部' ? null : typeKeys[_type];
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PracticeScreen(mode: 'select', subject: subject, paperId: paperId, type: type),
              ),
            );
          },
          icon: const Icon(Icons.play_arrow),
          label: const Text('开始练习'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Tab 5：我
// ---------------------------------------------------------------------------
class MeTab extends StatefulWidget {
  const MeTab({super.key});

  @override
  State<MeTab> createState() => _MeTabState();
}

class _MeTabState extends State<MeTab> {
  final _repo = QuestionRepository();
  Map<String, Object?>? _stats;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await _repo.getOverallStats();
    if (!mounted) return;
    setState(() => _stats = s);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = _stats;
    final accuracy = (s?['accuracy'] as double?) ?? 0.0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        _profileCard(theme),
        const SizedBox(height: 12),
        _statsCard(theme, s, accuracy),
        const SizedBox(height: 20),
        Text('学习管理', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: theme.colorScheme.onSurface)),
        const SizedBox(height: 10),
        Card(
          child: Column(
            children: [
              _menuTile(
                theme,
                Icons.error_outline_rounded,
                const Color(0xFFEF4444),
                title: const Text('错题本'),
                subtitle: const Text('按科目重做，可移出错题本'),
                onTap: () async {
                  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const WrongBookScreen()));
                  if (mounted) _load();
                },
              ),
              const Divider(indent: 64),
              _menuTile(
                theme,
                Icons.star_border_rounded,
                const Color(0xFFF59E0B),
                title: const Text('收藏列表'),
                subtitle: const Text('把喜欢的题单独练'),
                onTap: () async {
                  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const FavoritesScreen()));
                  if (mounted) _load();
                },
              ),
              const Divider(indent: 64),
              _menuTile(
                theme,
                Icons.history_rounded,
                const Color(0xFF2563EB),
                title: const Text('做过的试卷记录'),
                subtitle: const Text('查看每次分数和答对题数'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PaperHistoryScreen())),
              ),
              const Divider(indent: 64),
              _menuTile(
                theme,
                Icons.bar_chart_rounded,
                const Color(0xFF8B5CF6),
                title: const Text('统计'),
                subtitle: const Text('按题型/章节看正确率'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StatsScreen())),
              ),
              const Divider(indent: 64),
              _menuTile(
                theme,
                Icons.settings_outlined,
                const Color(0xFF64748B),
                title: const Text('设置'),
                subtitle: const Text('夜间模式、AI 配置'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen())),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _profileCard(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E3A8A).withOpacity(0.25),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.16),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withOpacity(0.30), width: 2),
            ),
            child: const Icon(Icons.auto_stories_rounded, color: Colors.white, size: 30),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('我的学习', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('每天进步一点，稳稳上岸', style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 13)),
              ],
            ),
          ),
          const Icon(Icons.auto_awesome, color: Colors.white54),
        ],
      ),
    );
  }

  Widget _statsCard(ThemeData theme, Map<String, Object?>? s, double accuracy) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
        child: s == null
            ? const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator())
            : Row(
                children: [
                  Expanded(child: _miniStat(theme, '已做题', '${s['seenQuestions']}', '共 ${s['totalQuestions']} 题')),
                  Expanded(child: _miniStat(theme, '正确率', '${(accuracy * 100).toStringAsFixed(0)}%', '全部作答')),
                  Expanded(child: _miniStat(theme, '错题', '${s['wrongActive']}', '需巩固')),
                  Expanded(child: _miniStat(theme, '收藏', '${s['favorites']}', '随时练')),
                ],
              ),
      ),
    );
  }

  Widget _miniStat(ThemeData theme, String label, String value, String hint) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: theme.colorScheme.onSurface)),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface)),
        Text(hint, style: TextStyle(fontSize: 10, color: theme.colorScheme.onSurfaceVariant), maxLines: 1, overflow: TextOverflow.ellipsis),
      ],
    );
  }

  Widget _menuTile(ThemeData theme, IconData icon, Color color,
      {required Widget title, Widget? subtitle, VoidCallback? onTap}) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: color, size: 22),
      ),
      title: title,
      subtitle: subtitle,
      trailing: Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
      onTap: onTap,
    );
  }
}

// ---------------------------------------------------------------------------
// 错题本 / 收藏 / 试卷记录 / 统计
// ---------------------------------------------------------------------------
class WrongBookScreen extends StatefulWidget {
  const WrongBookScreen({super.key});

  @override
  State<WrongBookScreen> createState() => _WrongBookScreenState();
}

class _WrongBookScreenState extends State<WrongBookScreen> {
  final _repo = QuestionRepository();
  String _subject = '全部';
  bool _loading = true;
  List<Question> _questions = [];
  Map<String, Map<String, Object?>> _states = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final qs = await _repo.getQuestions(subject: _subject == '全部' ? null : _subject, wrongOnly: true);
    final states = await _repo.getAllStates();
    if (!mounted) return;
    setState(() {
      _questions = qs;
      _states = states;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('错题本')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              children: ['全部', '语文', '数学', '职测', '英语']
                  .map((s) => ChoiceChip(
                        label: Text(s),
                        selected: _subject == s,
                        onSelected: (_) {
                          setState(() => _subject = s);
                          _load();
                        },
                      ))
                  .toList(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _questions.isEmpty
                    ? null
                    : () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PracticeScreen(
                              mode: 'wrong',
                              subject: _subject == '全部' ? null : _subject,
                            ),
                          ),
                        );
                        if (mounted) _load();
                      },
                icon: const Icon(Icons.play_arrow),
                label: Text('开始重做（${_questions.length} 题）'),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _questions.isEmpty
                    ? const Center(child: Text('还没有错题'))
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _questions.length,
                        itemBuilder: (_, i) {
                          final q = _questions[i];
                          final w = (_states[q.id]?['wrong_count'] as num?)?.toInt() ?? 0;
                          return Card(
                            child: ListTile(
                              title: Text(q.stem, maxLines: 3, overflow: TextOverflow.ellipsis),
                              subtitle: Text('${q.subject} · 错 $w 次 · 答案 ${q.answer}', maxLines: 2, overflow: TextOverflow.ellipsis),
                              trailing: IconButton(
                                tooltip: '移出错题本',
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () async {
                                  await _repo.setWrongActive(q, false);
                                  if (mounted) _load();
                                },
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  final _repo = QuestionRepository();
  bool _loading = true;
  List<Question> _questions = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final qs = await _repo.getQuestions(favoriteOnly: true);
    if (!mounted) return;
    setState(() {
      _questions = qs;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('收藏列表')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _questions.isEmpty
                    ? null
                    : () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => const PracticeScreen(mode: 'favorite')),
                        );
                        if (mounted) _load();
                      },
                icon: const Icon(Icons.play_arrow),
                label: Text('开始练习（${_questions.length} 题）'),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _questions.isEmpty
                    ? const Center(child: Text('还没有收藏'))
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _questions.length,
                        itemBuilder: (_, i) {
                          final q = _questions[i];
                          return Card(
                            child: ListTile(
                              title: Text(q.stem, maxLines: 3, overflow: TextOverflow.ellipsis),
                              subtitle: Text('${q.subject} · ${q.typeLabel}'),
                              trailing: IconButton(
                                icon: const Icon(Icons.star),
                                onPressed: () async {
                                  await _repo.setFavorite(q, false);
                                  if (mounted) _load();
                                },
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class PaperHistoryScreen extends StatelessWidget {
  const PaperHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = QuestionRepository();
    return Scaffold(
      appBar: AppBar(title: const Text('试卷记录')),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: repo.getPaperHistory(),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final rows = snap.data!;
          if (rows.isEmpty) return const Center(child: Text('还没有做过的试卷'));
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: rows.length,
            itemBuilder: (_, i) {
              final r = rows[i];
              return Card(
                child: ListTile(
                  onTap: () async {
                    final sessionId = (r['id'] as num?)?.toInt();
                    if (sessionId == null) return;
                    final result = await repo.loadPaperResult(sessionId);
                    if (!context.mounted || result == null) return;
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => PaperResultScreen(result: result)),
                    );
                  },
                  title: Text(r['paper_name']?.toString() ?? ''),
                  subtitle: Text('${formatDate(r['finished_at'])} · 答对 ${r['correct_count']} 题'),
                  trailing: Text('${formatScore(r['score'] as num?)} / ${r['full_score']} 分', style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = QuestionRepository();
    return Scaffold(
      appBar: AppBar(title: const Text('统计')),
      body: FutureBuilder<List<Object>>(
        future: Future.wait<Object>([
          repo.getOverallStats(),
          repo.getTypeStats(),
          repo.getChapterStats(),
        ]),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final overall = snap.data![0] as Map<String, Object?>;
          final typeStats = (snap.data![1] as Map<String, List<Map<String, Object?>>>)['rows'] ?? [];
          final chapterStats = snap.data![2] as List<Map<String, Object?>>;
          final acc = (overall['accuracy'] as double?) ?? 0.0;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('总览', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text('已做题 ${overall['seenQuestions']} / ${overall['totalQuestions']}'),
                      Text('正确率 ${(acc * 100).toStringAsFixed(1)}%'),
                      Text('错题 ${overall['wrongActive']} · 收藏 ${overall['favorites']}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text('按题型', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ...typeStats.map((r) => _statTile(context, r['type']?.toString() ?? '', r['total'], r['correct'])),
              const SizedBox(height: 8),
              const Text('按章节/考点', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ...chapterStats.map((r) => _statTile(context, r['chapter']?.toString() ?? '未分类', r['total'], r['correct'])),
            ],
          );
        },
      ),
    );
  }

  Widget _statTile(BuildContext context, String label, dynamic total, dynamic correct) {
    final t = (total as num?)?.toInt() ?? 0;
    final c = (correct as num?)?.toInt() ?? 0;
    final acc = t == 0 ? 0.0 : c / t;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(label.isEmpty ? '未分类' : label, style: const TextStyle(fontWeight: FontWeight.w600))),
                Text('$c / $t · ${(acc * 100).toStringAsFixed(0)}%'),
              ],
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(value: acc),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 设置
// ---------------------------------------------------------------------------
class AiProviderPreset {
  final String name;
  final String baseUrl;
  final List<String> models;
  final String hint;
  const AiProviderPreset(this.name, this.baseUrl, this.models, this.hint);
}

const aiProviderPresets = [
  AiProviderPreset(
    'DeepSeek 官方',
    'https://api.deepseek.com/v1',
    ['deepseek-flash', 'deepseek-v4-pro'],
    '推荐：Base URL 自动填写，只需填 API Key 并选择模型。',
  ),
  AiProviderPreset(
    'OpenAI 官方',
    'https://api.openai.com/v1',
    ['gpt-4o-mini', 'gpt-4o'],
    '需要可访问 OpenAI 的网络。',
  ),
  AiProviderPreset(
    '自定义网关',
    '',
    [],
    '其他 OpenAI 兼容网关，手动填写 Base URL 和模型名。',
  ),
];

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _key = TextEditingController();
  final _customBase = TextEditingController();
  final _customModel = TextEditingController();
  int _providerIndex = 0;
  String _model = '';
  bool _obscureKey = true;

  bool get _isCustom => _providerIndex == aiProviderPresets.length - 1;
  String get _currentBase =>
      _isCustom ? _customBase.text.trim() : aiProviderPresets[_providerIndex].baseUrl;
  String get _currentModel => _isCustom ? _customModel.text.trim() : _model;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    _key.text = app.aiApiKey;
    final savedBase = app.aiBaseUrl.trim();
    int idx;
    if (savedBase.isEmpty) {
      idx = 0;
    } else {
      idx = aiProviderPresets.indexWhere((p) {
        if (p.baseUrl.isEmpty) return false;
        final a = p.baseUrl.replaceAll(RegExp(r'/+$'), '');
        final b = savedBase.replaceAll(RegExp(r'/+$'), '');
        return a == b || (a == 'https://api.deepseek.com/v1' && b == 'https://api.deepseek.com');
      });
      if (idx < 0) idx = aiProviderPresets.length - 1;
    }
    _providerIndex = idx;
    final preset = aiProviderPresets[idx];
    if (preset.baseUrl.isNotEmpty) {
      _customBase.text = preset.baseUrl;
      _model = preset.models.contains(app.aiModel) ? app.aiModel : preset.models.first;
      _customModel.text = _model;
    } else {
      _customBase.text = app.aiBaseUrl;
      _customModel.text = app.aiModel;
      _model = app.aiModel;
    }
  }

  @override
  void dispose() {
    _key.dispose();
    _customBase.dispose();
    _customModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final theme = Theme.of(context);
    final preset = aiProviderPresets[_providerIndex];
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: const Text('夜间模式'),
                  subtitle: const Text('全局深色/浅色切换，记住选择'),
                  value: app.darkMode,
                  onChanged: (v) => app.setDarkMode(v),
                ),
                const Divider(indent: 56),
                SwitchListTile(
                  secondary: const Icon(Icons.shuffle_rounded),
                  title: const Text('选项乱序'),
                  subtitle: const Text('只打乱显示顺序，判分仍按选项内容'),
                  value: app.shuffleOptions,
                  onChanged: (v) => app.setShuffleOptions(v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.auto_awesome, color: Color(0xFF2563EB), size: 22),
              ),
              const SizedBox(width: 10),
              const Text('AI 服务', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '选好服务商后，Base URL 自动填写；只需填 API Key，再选择模型。',
            style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<int>(
                    value: _providerIndex,
                    decoration: const InputDecoration(
                      labelText: 'API 服务商',
                      prefixIcon: Icon(Icons.cloud_outlined),
                    ),
                    items: List.generate(
                      aiProviderPresets.length,
                      (i) => DropdownMenuItem(
                        value: i,
                        child: Text(aiProviderPresets[i].name),
                      ),
                    ),
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() {
                        _providerIndex = v;
                        final p = aiProviderPresets[v];
                        if (p.baseUrl.isNotEmpty) {
                          _customBase.text = p.baseUrl;
                          _model = p.models.contains(_model) ? _model : p.models.first;
                          _customModel.text = _model;
                        } else {
                          _customBase.text = _customBase.text.isEmpty
                              ? 'https://api.deepseek.com/v1'
                              : _customBase.text;
                          _customModel.text = _customModel.text.isEmpty ? _model : _customModel.text;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  if (!_isCustom) ...[
                    TextFormField(
                      key: ValueKey(preset.baseUrl),
                      initialValue: preset.baseUrl,
                      readOnly: true,
                      decoration: const InputDecoration(
                        labelText: 'API Base URL',
                        prefixIcon: Icon(Icons.link_rounded),
                        suffixIcon: Icon(Icons.lock_outline, size: 18),
                        helperText: '自动填写，不需要手动输入',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _model,
                      decoration: const InputDecoration(
                        labelText: '模型名',
                        prefixIcon: Icon(Icons.memory_rounded),
                      ),
                      items: preset.models
                          .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                          .toList(),
                      onChanged: (v) => setState(() => _model = v ?? preset.models.first),
                    ),
                  ] else ...[
                    TextField(
                      controller: _customBase,
                      decoration: const InputDecoration(
                        labelText: 'API Base URL',
                        hintText: 'https://example.com/v1',
                        prefixIcon: Icon(Icons.link_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _customModel,
                      decoration: const InputDecoration(
                        labelText: '模型名',
                        hintText: '例如 deepseek-flash',
                        prefixIcon: Icon(Icons.memory_rounded),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: _key,
                    obscureText: _obscureKey,
                    decoration: InputDecoration(
                      labelText: 'API Key',
                      prefixIcon: const Icon(Icons.key_rounded),
                      suffixIcon: IconButton(
                        icon: Icon(_obscureKey ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _obscureKey = !_obscureKey),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    preset.hint,
                    style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () async {
                        final base = _currentBase;
                        final model = _currentModel;
                        if (base.isEmpty || model.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('请先选择服务商和模型，或填写自定义 Base URL/模型名')),
                          );
                          return;
                        }
                        await app.setAiConfig(base, _key.text, model);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              app.aiConfigured
                                  ? 'AI 配置已保存：$model'
                                  : '已保存，但 API Key 还没填',
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('保存 AI 配置'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        app.aiConfigured ? Icons.check_circle : Icons.info_outline,
                        size: 18,
                        color: app.aiConfigured ? Colors.green : theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          app.aiConfigured
                              ? '当前状态：AI 已配置 · ${app.aiModel}'
                              : '当前状态：AI 未配置',
                          style: TextStyle(
                            fontSize: 13,
                            color: app.aiConfigured ? Colors.green : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('关于', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: theme.colorScheme.onSurface)),
                  const SizedBox(height: 8),
                  Text(
                    '题库版本：399 题 / 11 套试卷\n全部试卷已补全；补充题会显示“补充题（非原题）”。\n错题、收藏、复习进度、试卷进度都保存在本机。',
                    style: TextStyle(fontSize: 13, height: 1.6, color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
