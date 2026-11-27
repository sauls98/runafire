import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:video_player/video_player.dart';

import '../theme.dart';

/// Nota de voz grabada, lista para enviar.
class RecordedVoice {
  const RecordedVoice(this.bytes, this.seconds);

  final Uint8List bytes;
  final int seconds;
}

/// Graba notas de voz cortas (AAC .m4a, mono, 64 kbps: ~0,5 MB por minuto). MÃ¡ximo 3 minutos.
class VoiceRecorder {
  static const maxSeconds = 180;

  final AudioRecorder _recorder = AudioRecorder();
  DateTime? _startedAt;
  String? _path;

  bool get recording => _startedAt != null;

  int get elapsed => _startedAt == null ? 0 : DateTime.now().difference(_startedAt!).inSeconds;

  /// Pide el micrÃ³fono y empieza a grabar. Devuelve false si no hay permiso.
  Future<bool> start() async {
    if (!await _recorder.hasPermission()) return false;
    final dir = await getTemporaryDirectory();
    _path = '${dir.path}/runa-voz-${DateTime.now().millisecondsSinceEpoch}.m4a';
    await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000, sampleRate: 44100, numChannels: 1), path: _path!);
    _startedAt = DateTime.now();
    return true;
  }

  /// Termina y devuelve la nota (null si durÃ³ menos de un segundo).
  Future<RecordedVoice?> stop() async {
    final seconds = elapsed;
    _startedAt = null;
    final path = await _recorder.stop() ?? _path;
    if (path == null) return null;
    final file = File(path);
    try {
      if (seconds < 1 || !await file.exists()) return null;
      return RecordedVoice(await file.readAsBytes(), seconds.clamp(1, maxSeconds));
    } finally {
      unawaited(file.delete().then((_) => null, onError: (Object _) => null));
    }
  }

  Future<void> cancel() async {
    _startedAt = null;
    try {
      await _recorder.cancel();
    } catch (_) {}
  }

  void dispose() {
    unawaited(_recorder.dispose());
  }
}

String voiceClock(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

/// Barra que reemplaza al teclado mientras se graba: tiempo, cancelar y enviar.
class VoiceRecordingBar extends StatelessWidget {
  const VoiceRecordingBar({super.key, required this.seconds, required this.onCancel, required this.onSend});

  final int seconds;
  final VoidCallback onCancel;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      IconButton(key: const ValueKey('voice-cancel'), tooltip: 'Cancelar', onPressed: onCancel, icon: const Icon(CupertinoIcons.trash, color: Color(0xffdc2626))),
      const _RecDot(),
      const SizedBox(width: 8),
      Expanded(
        child: Text('Grabando ${voiceClock(seconds)} / ${voiceClock(VoiceRecorder.maxSeconds)}',
            style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
      ),
      IconButton.filled(
        key: const ValueKey('voice-send'),
        tooltip: 'Enviar nota de voz',
        style: IconButton.styleFrom(backgroundColor: RunaColors.gold, foregroundColor: RunaColors.ink),
        onPressed: onSend,
        icon: const Icon(CupertinoIcons.paperplane_fill),
      ),
    ]);
  }
}

class _RecDot extends StatefulWidget {
  const _RecDot();

  @override
  State<_RecDot> createState() => _RecDotState();
}

class _RecDotState extends State<_RecDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: Tween(begin: 0.3, end: 1.0).animate(_c),
        child: Container(width: 12, height: 12, decoration: const BoxDecoration(color: Color(0xffdc2626), shape: BoxShape.circle)),
      );
}

/// Reproductor de una nota de voz dentro de una burbuja de chat. Descarga el audio solo al tocar â–¶.
class VoiceNotePlayer extends StatefulWidget {
  const VoiceNotePlayer({super.key, required this.url, this.seconds = 0, this.mine = false});

  final String url;
  final int seconds;
  final bool mine;

  @override
  State<VoiceNotePlayer> createState() => _VoiceNotePlayerState();
}

class _VoiceNotePlayerState extends State<VoiceNotePlayer> {
  VideoPlayerController? _c;
  bool _loading = false;
  bool _failed = false;

  @override
  void dispose() {
    _c?.removeListener(_changed);
    _c?.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    final c = _c!;
    if (c.value.isInitialized && !c.value.isPlaying && c.value.position >= c.value.duration && c.value.duration > Duration.zero) {
      c.seekTo(Duration.zero);
    }
    setState(() {});
  }

  Future<void> _toggle() async {
    HapticFeedback.selectionClick();
    final current = _c;
    if (current != null && current.value.isInitialized) {
      current.value.isPlaying ? await current.pause() : await current.play();
      return;
    }
    setState(() {
      _loading = true;
      _failed = false;
    });
    final c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    try {
      await c.initialize();
      c.addListener(_changed);
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _c = c;
        _loading = false;
      });
      await c.play();
    } catch (_) {
      await c.dispose();
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final playing = c?.value.isPlaying ?? false;
    final total = c != null && c.value.isInitialized && c.value.duration > Duration.zero ? c.value.duration : Duration(seconds: widget.seconds);
    final position = c?.value.position ?? Duration.zero;
    final progress = total.inMilliseconds <= 0 ? 0.0 : (position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    final fg = widget.mine ? RunaColors.ink : RunaColors.text;
    return SizedBox(
      width: 210,
      child: Row(children: [
        InkResponse(
          key: const ValueKey('voice-play'),
          onTap: _loading ? null : _toggle,
          radius: 24,
          child: Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: widget.mine ? RunaColors.ink : RunaColors.gold, shape: BoxShape.circle),
            child: _loading
                ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: widget.mine ? RunaColors.gold : RunaColors.ink))
                : Icon(_failed ? CupertinoIcons.exclamationmark : (playing ? CupertinoIcons.pause_fill : CupertinoIcons.play_fill), size: 18, color: widget.mine ? RunaColors.gold : RunaColors.ink),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: progress, minHeight: 5, backgroundColor: fg.withOpacity(0.15), valueColor: AlwaysStoppedAnimation(fg.withOpacity(0.8))),
            ),
            const SizedBox(height: 4),
            Text(
              _failed ? 'No se pudo reproducir' : 'ðŸŽ¤ ${voiceClock((playing || position > Duration.zero ? position : total).inSeconds)}',
              style: TextStyle(fontSize: 11.5, color: fg.withOpacity(0.75), fontWeight: FontWeight.w600),
            ),
          ]),
        ),
      ]),
    );
  }
}
