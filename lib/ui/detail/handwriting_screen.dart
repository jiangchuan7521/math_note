import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/app_theme.dart';

/// 手写备注画板：涂写 → 导出 PNG → 回调保存并返回文件路径。
class HandwritingScreen extends StatefulWidget {
  const HandwritingScreen({super.key, required this.onSave});

  final Future<String> Function(Uint8List bytes) onSave;

  @override
  State<HandwritingScreen> createState() => _HandwritingScreenState();
}

class _Stroke {
  _Stroke(this.color, this.width);
  final Color color;
  final double width;
  final List<Offset> points = [];
}

class _HandwritingScreenState extends State<HandwritingScreen> {
  final GlobalKey _canvasKey = GlobalKey();
  final List<_Stroke> _strokes = [];
  _Stroke? _current;

  Color _color = AppColors.ink;
  double _width = 3.2;
  bool _saving = false;

  static const _palette = [
    AppColors.ink,
    Color(0xFF2C4F72),
    AppColors.coral,
    AppColors.green,
  ];

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _strokes.isEmpty,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final leave = await _confirmDiscard();
        if (leave && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _onBack,
          ),
          title: const Text('手写备注'),
          actions: [
            IconButton(
              tooltip: '撤销',
              onPressed: _strokes.isEmpty
                  ? null
                  : () => setState(() => _strokes.removeLast()),
              icon: const Icon(Icons.undo_rounded),
            ),
            IconButton(
              tooltip: '清空',
              onPressed: _strokes.isEmpty
                  ? null
                  : () => setState(() => _strokes.clear()),
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: Column(
          children: [
            _buildToolbar(),
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.line),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: RepaintBoundary(
                  key: _canvasKey,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _PaperPainter(),
                          child: const SizedBox.expand(),
                        ),
                      ),
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onPanStart: (details) {
                            setState(() {
                              _current = _Stroke(_color, _width)
                                ..points.add(details.localPosition);
                              _strokes.add(_current!);
                            });
                          },
                          onPanUpdate: (details) {
                            if (_current == null) return;
                            setState(() {
                              _current!.points.add(details.localPosition);
                            });
                          },
                          onPanEnd: (_) {
                            _current = null;
                          },
                          child: CustomPaint(
                            painter: _StrokePainter(_strokes),
                            size: Size.infinite,
                          ),
                        ),
                      ),
                      if (_strokes.isEmpty)
                        const Positioned.fill(
                          child: IgnorePointer(
                            child: Center(
                              child: Text(
                                '在这里写下你的思路或提醒\n支持双指缩放查看原题',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.8,
                                  color: AppColors.inkFaint,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Row(
                  children: [
                    const Icon(Icons.draw_outlined,
                        size: 15, color: AppColors.inkFaint),
                    const SizedBox(width: 6),
                    const Text(
                      'PNG 保存到本地',
                      style: TextStyle(fontSize: 11, color: AppColors.inkFaint),
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: _strokes.isEmpty || _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_rounded, size: 17),
                      label: Text(_saving ? '保存中...' : '保存备注'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToolbar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Row(
        children: [
          for (final color in _palette)
            GestureDetector(
              onTap: () => setState(() => _color = color),
              child: Container(
                width: 26,
                height: 26,
                margin: const EdgeInsets.only(right: 10),
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _color == color ? AppColors.paper : Colors.transparent,
                    width: 2,
                  ),
                  boxShadow: _color == color
                      ? [
                          BoxShadow(
                            color: color.withValues(alpha: 0.4),
                            blurRadius: 0,
                            spreadRadius: 3,
                          ),
                        ]
                      : null,
                ),
              ),
            ),
          const SizedBox(width: 4),
          Container(width: 1, height: 20, color: AppColors.line),
          const SizedBox(width: 12),
          for (final width in [2.2, 3.2, 4.8])
            GestureDetector(
              onTap: () => setState(() => _width = width),
              child: Container(
                width: 32,
                height: 28,
                margin: const EdgeInsets.only(right: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _width == width
                      ? AppColors.primarySoft
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Container(
                  width: width * 2.4,
                  height: width * 2.4,
                  decoration: BoxDecoration(
                    color: _color,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _onBack() async {
    if (_strokes.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    final leave = await _confirmDiscard();
    if (leave && mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<bool> _confirmDiscard() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('放弃这幅手写？'),
        content: const Text('未保存的笔迹会丢失。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('继续书写'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('放弃'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final boundary = _canvasKey.currentContext!.findRenderObject()
          as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw StateError('无法导出图片');
      final path = await widget.onSave(byteData.buffer.asUint8List());
      if (!mounted) return;
      Navigator.of(context).pop(path);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('保存手写失败：$e')),
      );
    }
  }
}

class _PaperPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.lineSoft.withValues(alpha: 0.7)
      ..strokeWidth = 0.8;
    const gap = 34.0;
    for (var y = gap; y < size.height; y += gap) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    final margin = Paint()
      ..color = AppColors.coral.withValues(alpha: 0.12)
      ..strokeWidth = 1;
    canvas.drawLine(const Offset(34, 0), Offset(34, size.height), margin);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _StrokePainter extends CustomPainter {
  _StrokePainter(this.strokes);
  final List<_Stroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      if (stroke.points.isEmpty) continue;
      final paint = Paint()
        ..color = stroke.color
        ..strokeWidth = stroke.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      if (stroke.points.length == 1) {
        canvas.drawCircle(stroke.points.first, stroke.width / 2, paint);
        continue;
      }
      final path = Path()..moveTo(stroke.points.first.dx, stroke.points.first.dy);
      for (var i = 1; i < stroke.points.length; i++) {
        path.lineTo(stroke.points[i].dx, stroke.points[i].dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _StrokePainter oldDelegate) => true;
}
