import 'package:material_ui/material_ui.dart';

import 'core.dart';

/// 只用于显示排版：按原段落分段；超长段落在句号/问号处拆开，不删改原文。
List<String> materialParagraphs(String text) {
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

class MaterialTextBlock extends StatefulWidget {
  final Question question;
  const MaterialTextBlock({super.key, required this.question});

  @override
  State<MaterialTextBlock> createState() => _MaterialTextBlockState();
}

class _MaterialTextBlockState extends State<MaterialTextBlock> {
  final _repo = QuestionRepository();
  final _searchCtrl = TextEditingController();
  final _paraKeys = <GlobalKey>[];

  List<String> _paragraphs = [];
  List<List<int>> _marks = [];
  List<int> _matches = [];
  int _currentMatch = 0;
  String _query = '';
  bool _loading = true;
  bool _saving = false;

  bool get _enabled => widget.question.subject == '语文';

  int _baseOf(int i) {
    var base = 0;
    for (var j = 0; j < i; j++) {
      base += _paragraphs[j].length + 1;
    }
    return base;
  }

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void didUpdateWidget(covariant MaterialTextBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question.id != widget.question.id || oldWidget.question.material != widget.question.material) {
      _init();
    }
  }

  Future<void> _init() async {
    _paragraphs = materialParagraphs(widget.question.material ?? '');
    _paraKeys
      ..clear()
      ..addAll(List.generate(_paragraphs.length, (_) => GlobalKey()));
    _marks = [];
    _matches = [];
    _query = '';
    _currentMatch = 0;
    _searchCtrl.clear();
    _loading = true;
    if (mounted) setState(() {});
    final qid = widget.question.id;
    if (_enabled) {
      try {
        final loaded = await _repo.getMaterialMarks(qid);
        if (!mounted || widget.question.id != qid) return;
        _marks = loaded;
      } catch (_) {
        _marks = [];
      }
    }
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _recomputeMatches() {
    _matches = [];
    if (!_enabled || _query.trim().isEmpty) {
      _currentMatch = 0;
      return;
    }
    final canonical = _paragraphs.join('\n').toLowerCase();
    final needle = _query.trim().toLowerCase();
    if (needle.isEmpty) return;
    var from = 0;
    while (from <= canonical.length - needle.length) {
      final at = canonical.indexOf(needle, from);
      if (at < 0) break;
      _matches.add(at);
      from = at + needle.length;
    }
    if (_matches.isEmpty) {
      _currentMatch = 0;
    } else if (_currentMatch >= _matches.length) {
      _currentMatch = 0;
    }
  }

  void _onSearchChanged(String value) {
    setState(() {
      _query = value;
      _currentMatch = 0;
      _recomputeMatches();
    });
    _locateCurrentMatch();
  }

  void _goMatch(int delta) {
    if (_matches.isEmpty) return;
    setState(() {
      _currentMatch = (_currentMatch + delta) % _matches.length;
      if (_currentMatch < 0) _currentMatch += _matches.length;
    });
    _locateCurrentMatch();
  }

  void _locateCurrentMatch() {
    if (_matches.isEmpty) return;
    final offset = _matches[_currentMatch];
    var idx = 0;
    for (var i = 0; i < _paragraphs.length; i++) {
      final end = _baseOf(i) + _paragraphs[i].length;
      if (offset >= _baseOf(i) && offset < end) {
        idx = i;
        break;
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = idx < _paraKeys.length ? _paraKeys[idx].currentContext : null;
      if (!mounted || ctx == null) return;
      Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 250), alignment: 0.18);
    });
  }

  Future<void> _saveMarks(List<List<int>> next) async {
    final qid = widget.question.id;
    setState(() {
      _marks = next;
      _saving = true;
    });
    try {
      await _repo.saveMaterialMarks(qid, next);
    } catch (_) {}
    if (mounted && widget.question.id == qid) {
      setState(() => _saving = false);
    }
  }

  Future<void> _toggleMark(int start, int end) async {
    if (!_enabled) return;
    final a = start < end ? start : end;
    final b = start < end ? end : start;
    if (b <= a) return;
    final next = <List<int>>[];
    var intersect = false;
    for (final m in _marks) {
      final x = m[0], y = m[1];
      if (y <= a || x >= b) {
        next.add([x, y]);
      } else {
        intersect = true;
        if (x < a) next.add([x, a]);
        if (y > b) next.add([b, y]);
      }
    }
    if (!intersect) next.add([a, b]);
    next.sort((x, y) => x[0].compareTo(y[0]));
    // merge adjacent / overlapping ranges.
    final merged = <List<int>>[];
    for (final m in next) {
      if (merged.isNotEmpty && m[0] <= merged.last[1]) {
        if (m[1] > merged.last[1]) merged.last[1] = m[1];
      } else {
        merged.add([m[0], m[1]]);
      }
    }
    await _saveMarks(merged);
  }

  bool _overlapsMark(int a, int b) {
    for (final m in _marks) {
      if (m[1] > a && m[0] < b) return true;
    }
    return false;
  }

  List<TextSpan> _spansFor(int i, TextStyle base) {
    final text = _paragraphs[i];
    final baseOffset = _baseOf(i);
    final end = baseOffset + text.length;
    final boundaries = <int>{0, text.length};
    for (final m in _marks) {
      if (m[1] > baseOffset && m[0] < end) {
        boundaries.add((m[0] - baseOffset).clamp(0, text.length).toInt());
        boundaries.add((m[1] - baseOffset).clamp(0, text.length).toInt());
      }
    }
    for (var k = 0; k < _matches.length; k++) {
      final a = _matches[k];
      final b = a + _query.trim().length;
      if (b > baseOffset && a < end) {
        boundaries.add((a - baseOffset).clamp(0, text.length).toInt());
        boundaries.add((b - baseOffset).clamp(0, text.length).toInt());
      }
    }
    final points = boundaries.toList()..sort();
    final spans = <TextSpan>[];
    for (var j = 0; j < points.length - 1; j++) {
      final s = points[j], e = points[j + 1];
      if (e <= s) continue;
      final gs = baseOffset + s, ge = baseOffset + e;
      var marked = false;
      for (final m in _marks) {
        if (m[0] < ge && m[1] > gs) {
          marked = true;
          break;
        }
      }
      var inSearch = false;
      var currentSearch = false;
      for (var k = 0; k < _matches.length; k++) {
        final a = _matches[k];
        final b = a + _query.trim().length;
        if (b > gs && a < ge) {
          inSearch = true;
          if (k == _currentMatch) currentSearch = true;
          break;
        }
      }
      var style = base;
      if (marked) {
        style = style.copyWith(
          decoration: TextDecoration.underline,
          decorationThickness: 2,
          decorationColor: const Color(0xFF2563EB),
          backgroundColor: const Color(0x142563EB),
        );
      }
      if (inSearch) {
        style = style.copyWith(
          backgroundColor: currentSearch ? const Color(0x99FFB74D) : const Color(0x66FFE082),
        );
        if (marked) {
          style = style.copyWith(
            decoration: TextDecoration.underline,
            decorationThickness: 2,
            decorationColor: const Color(0xFF2563EB),
          );
        }
      }
      spans.add(TextSpan(text: text.substring(s, e), style: style));
    }
    return spans;
  }

  Widget _contextMenu(BuildContext context, EditableTextState state, int i) {
    final items = <ContextMenuButtonItem>[...state.contextMenuButtonItems];
    final selection = state.textEditingValue.selection;
    if (_enabled && selection.isValid && !selection.isCollapsed) {
      final s = selection.start < selection.end ? selection.start : selection.end;
      final e = selection.start < selection.end ? selection.end : selection.start;
      final gs = _baseOf(i) + s;
      final ge = _baseOf(i) + e;
      final removing = _overlapsMark(gs, ge);
      items.add(ContextMenuButtonItem(
        label: removing ? '取消划线' : '划线',
        onPressed: () {
          state.hideToolbar();
          _toggleMark(gs, ge);
        },
      ));
    }
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: state.contextMenuAnchors,
      buttonItems: items,
    );
  }

  Widget _searchBar(BuildContext context) {
    if (!_enabled) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final hasQuery = _query.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: _onSearchChanged,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: '清空查找',
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              _onSearchChanged('');
                            },
                          ),
                    hintText: '查找材料内容',
                    border: const OutlineInputBorder(),
                    contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                  ),
                ),
              ),
              if (hasQuery)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text(
                    _matches.isEmpty ? '0/0' : '${_currentMatch + 1}/${_matches.length}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              if (hasQuery)
                IconButton(
                  tooltip: '上一个',
                  icon: const Icon(Icons.keyboard_arrow_up),
                  onPressed: _matches.isEmpty ? null : () => _goMatch(-1),
                ),
              if (hasQuery)
                IconButton(
                  tooltip: '下一个',
                  icon: const Icon(Icons.keyboard_arrow_down),
                  onPressed: _matches.isEmpty ? null : () => _goMatch(1),
                ),
            ],
          ),
          Row(
            children: [
              const SizedBox(width: 2),
              if (_marks.isNotEmpty)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  onPressed: _saving ? null : () => _saveMarks([]),
                  icon: const Icon(Icons.format_clear, size: 16),
                  label: const Text('清除本题划线', style: TextStyle(fontSize: 12)),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    '长按选中文字，松开后在菜单里点“划线”；标点也可以一起选。',
                    style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              if (_saving) const SizedBox(width: 10, height: 10, child: CircularProgressIndicator(strokeWidth: 1.5)),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    if (_paragraphs.isEmpty) return const SizedBox.shrink();
    const baseStyle = TextStyle(fontSize: 17, height: 1.9, letterSpacing: 0.2);
    return Container(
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
          _searchBar(context),
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.5)),
            ),
          for (var i = 0; i < _paragraphs.length; i++)
            Padding(
              key: _paraKeys.length > i ? _paraKeys[i] : null,
              padding: EdgeInsets.only(bottom: i == _paragraphs.length - 1 ? 0 : 12),
              child: SelectableText.rich(
                TextSpan(style: baseStyle, children: _spansFor(i, baseStyle)),
                onSelectionChanged: _enabled
                    ? (selection, cause) {}
                    : null,
                contextMenuBuilder: _enabled
                    ? (context, state) => _contextMenu(context, state, i)
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}
