import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';

import '../../core/app_theme.dart';
import '../../core/formatters.dart';
import '../../models/wrong_question.dart';
import '../../services/media_store.dart';

/// 语音备注录制面板，保存后返回一条 [QuestionNote]。
class VoiceRecorderSheet extends StatefulWidget {
  const VoiceRecorderSheet({super.key, required this.media});

  final MediaStore media;

  static Future<QuestionNote?> show(BuildContext context, MediaStore media) {
    return showModalBottomSheet<QuestionNote>(
      context: context,
      isScrollControlled: true,
      builder: (_) => VoiceRecorderSheet(media: media),
    );
  }

  @override
  State<VoiceRecorderSheet> createState() => _VoiceRecorderSheetState();
}

class _VoiceRecorderSheetState extends State<VoiceRecorderSheet> {
  final AudioRecorder _recorder = AudioRecorder();
  Timer? _timer;
  final Stopwatch _stopwatch = Stopwatch();

  bool _recording = false;
  bool _starting = false;
  String? _path;
  String? _error;

  int get _elapsedMs => _stopwatch.elapsedMilliseconds;

  @override
  void dispose() {
    _timer?.cancel();
    if (_recording) {
      _recorder.stop();
    }
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _error = null;
      _starting = true;
    });
    try {
      final allowed = await _recorder.hasPermission();
      if (!allowed) {
        setState(() {
          _error = '未获得麦克风权限，请在系统设置中允许录音。';
          _starting = false;
        });
        return;
      }
      final path = await widget.media.newAudioPath();
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc),
        path: path,
      );
      _path = path;
      _stopwatch
        ..reset()
        ..start();
      _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
        if (mounted) setState(() {});
      });
      setState(() {
        _recording = true;
        _starting = false;
      });
    } catch (e) {
      setState(() {
        _error = '无法开始录音：$e';
        _starting = false;
      });
    }
  }

  Future<void> _stopAndSave() async {
    _timer?.cancel();
    _stopwatch.stop();
    try {
      final path = await _recorder.stop();
      final duration = _elapsedMs;
      if (!mounted) return;
      if (duration < 500) {
        setState(() {
          _recording = false;
          _error = '录音太短了，请至少说 1 秒。';
        });
        return;
      }
      Navigator.of(context).pop(
        QuestionNote(
          id: const Uuid().v4(),
          kind: NoteKind.voice,
          createdAt: DateTime.now(),
          path: path ?? _path,
          durationMs: duration,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _recording = false;
        _error = '保存录音失败：$e';
      });
    }
  }

  Future<void> _cancel() async {
    _timer?.cancel();
    _stopwatch.stop();
    if (_recording) {
      try {
        await _recorder.stop();
      } catch (_) {}
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(22, 12, 22, 18 + bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.line,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              '语音备注',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _recording ? '正在录音，点击停止并保存' : '录下讲题时的思路，比写字更快',
              style: const TextStyle(fontSize: 12, color: AppColors.inkFaint),
            ),
            const SizedBox(height: 22),
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 116,
              height: 116,
              decoration: BoxDecoration(
                color: _recording ? AppColors.coralSoft : AppColors.primarySoft,
                shape: BoxShape.circle,
                border: Border.all(
                  color: _recording
                      ? AppColors.coral.withValues(alpha: 0.4)
                      : AppColors.primary.withValues(alpha: 0.2),
                  width: 2,
                ),
              ),
              alignment: Alignment.center,
              child: Icon(
                _recording ? Icons.graphic_eq_rounded : Icons.mic_none_rounded,
                size: 46,
                color: _recording ? AppColors.coral : AppColors.primary,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              formatDuration(_elapsedMs),
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w300,
                letterSpacing: 1,
                color: _recording ? AppColors.coral : AppColors.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: AppColors.coral),
              ),
            ],
            const SizedBox(height: 22),
            Row(
              children: [
                TextButton(
                  onPressed: _cancel,
                  child: const Text('取消'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _starting
                        ? null
                        : (_recording ? _stopAndSave : _start),
                    icon: Icon(
                      _recording ? Icons.stop_rounded : Icons.fiber_manual_record,
                      size: 18,
                    ),
                    label: Text(_recording ? '停止并保存' : '开始录音'),
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          _recording ? AppColors.coral : AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
