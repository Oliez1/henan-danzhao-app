import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'core.dart';

/// 手写草稿的一笔。坐标用 0..1 保存，换屏幕尺寸也不丢位置。
class ScratchStroke {
  final List<Offset> points;
  final Color color;
  final double width;
  final bool eraser;

  const ScratchStroke({
    required this.points,
    required this.color,
    required this.width,
    this.eraser = false,
  });

  Map<String, dynamic> toJson() => {
        'color': color.toARGB32(),
        'width': width,
        'eraser': eraser,
        'points': points.map((p) => [p.dx, p.dy]).toList(),
      };

  factory ScratchStroke.fromJson(Map<String, dynamic> m) {
    final rawPoints = (m['points'] as List?) ?? const [];
    final points = <Offset>[];
    for (final p in rawPoints) {
      if (p is List && p.length >= 2) {
        points.add(Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()));
      }
    }
    return ScratchStroke(
      points: points,
      color: Color((m['color'] as num?)?.toInt() ?? 0xFF111827),
      width: (m['width'] as num?)?.toDouble() ?? 3,
      eraser: m['eraser'] == true,
    );
  }
}

Future<void> showScratchpadSheet(BuildContext context, String questionId) {
  final height = MediaQuery.sizeOf(context).height * 0.58;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    enableDrag: false,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => SizedBox(
      height: height,
      child: ScratchpadSheet(questionId: questionId),
    ),
  );
}

class ScratchpadSheet extends StatefulWidget {
  final String questionId;
  const ScratchpadSheet({super.key, required this.questionId});

  @override
  State<ScratchpadSheet> createState() => _ScratchpadSheetState();
}

class _ScratchpadSheetState extends State<ScratchpadSheet> {
  static const _palette = [
    Color(0xFF111827),
    Color(0xFF2563EB),
    Color(0xFFDC2626),
    Color(0xFF059669),
  ];

  final _repo = QuestionRepository();
  final _strokes = <ScratchStroke>[];
  var _active = <Offset>[];
  var _color = _palette.first;
  var _eraser = false;
  var _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final raw = await _repo.getScratch(widget.questionId);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List;
        _strokes.addAll(list.map((e) => ScratchStroke.fromJson(Map<String, dynamic>.from(e as Map))));
      }
    } catch (_) {
      // 损坏的旧草稿按空白处理。
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final raw = jsonEncode(_strokes.map((s) => s.toJson()).toList());
    await _repo.saveScratch(widget.questionId, raw);
  }

  Offset _normalize(Offset local, Size size) {
    if (size.width <= 0 || size.height <= 0) return Offset.zero;
    return Offset(
      (local.dx / size.width).clamp(0.0, 1.0).toDouble(),
      (local.dy / size.height).clamp(0.0, 1.0).toDouble(),
    );
  }

  void _start(Offset local, Size size) => setState(() => _active = [_normalize(local, size)]);

  void _update(Offset local, Size size) {
    if (_active.isEmpty) return;
    setState(() => _active.add(_normalize(local, size)));
  }

  void _end() {
    if (_active.isNotEmpty) {
      setState(() {
        _strokes.add(ScratchStroke(
          points: List<Offset>.from(_active),
          color: _eraser ? Colors.transparent : _color,
          width: _eraser ? 20 : 3.2,
          eraser: _eraser,
        ));
        _active = [];
      });
      _save();
    }
  }

  void _undo() {
    if (_strokes.isEmpty) return;
    setState(() => _strokes.removeLast());
    _save();
  }

  void _clear() {
    if (_strokes.isEmpty) return;
    setState(() {
      _strokes.clear();
      _active = [];
    });
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
        child: Column(
          children: [
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.edit_note_rounded, size: 22),
                const SizedBox(width: 6),
                const Text('草稿', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                  label: const Text('收起'),
                ),
              ],
            ),
            Row(
              children: [
                for (final c in _palette)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _eraser = false;
                        _color = c;
                      }),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: !_eraser && _color == c
                                ? theme.colorScheme.primary
                                : theme.colorScheme.outlineVariant,
                            width: !_eraser && _color == c ? 3 : 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
                IconButton(
                  tooltip: '橡皮',
                  isSelected: _eraser,
                  onPressed: () => setState(() => _eraser = true),
                  icon: Icon(Icons.auto_fix_high_outlined, color: _eraser ? Colors.orange : null),
                ),
                IconButton(
                  tooltip: '撤销',
                  onPressed: _strokes.isEmpty ? null : _undo,
                  icon: const Icon(Icons.undo_rounded),
                ),
                IconButton(
                  tooltip: '清空',
                  onPressed: _strokes.isEmpty ? null : _clear,
                  icon: const Icon(Icons.delete_sweep_outlined),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                clipBehavior: Clip.antiAlias,
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final size = Size(constraints.maxWidth, constraints.maxHeight);
                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onPanStart: (d) => _start(d.localPosition, size),
                            onPanUpdate: (d) => _update(d.localPosition, size),
                            onPanEnd: (_) => _end(),
                            onPanCancel: _end,
                            child: CustomPaint(
                              painter: _ScratchPainter(
                                strokes: _strokes,
                                active: _active,
                                activeColor: _eraser ? Colors.transparent : _color,
                                activeWidth: _eraser ? 20 : 3.2,
                                activeEraser: _eraser,
                              ),
                              child: const SizedBox.expand(),
                            ),
                          );
                        },
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '手指书写 · 草稿按题保存',
                style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScratchPainter extends CustomPainter {
  final List<ScratchStroke> strokes;
  final List<Offset> active;
  final Color activeColor;
  final double activeWidth;
  final bool activeEraser;

  const _ScratchPainter({
    required this.strokes,
    required this.active,
    required this.activeColor,
    required this.activeWidth,
    required this.activeEraser,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.saveLayer(Offset.zero & size, Paint());
    for (final s in strokes) {
      _draw(canvas, size, s.points, s.color, s.width, s.eraser);
    }
    if (active.isNotEmpty) {
      _draw(canvas, size, active, activeColor, activeWidth, activeEraser);
    }
    canvas.restore();
  }

  void _draw(Canvas canvas, Size size, List<Offset> points, Color color, double width, bool eraser) {
    if (points.isEmpty) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke
      ..blendMode = eraser ? BlendMode.clear : BlendMode.srcOver;
    if (points.length == 1) {
      final p = points.first;
      canvas.drawCircle(Offset(p.dx * size.width, p.dy * size.height), math.max(width / 2, 1).toDouble(), paint);
      return;
    }
    final path = Path();
    final first = points.first;
    path.moveTo(first.dx * size.width, first.dy * size.height);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx * size.width, p.dy * size.height);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ScratchPainter oldDelegate) => true;
}
