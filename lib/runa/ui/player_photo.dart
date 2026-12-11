import 'dart:typed_data';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../app_state.dart';
import '../runa_api.dart';
import '../theme.dart';
import 'feed_pages.dart';
import 'widgets.dart';

/// Imagen elegida del teléfono (cámara o galería), ya reducida para subirla.
class PickedImage {
  const PickedImage(this.bytes, this.name);

  final Uint8List bytes;
  final String name;
}

/// Pregunta si usar la cámara o la galería y devuelve la imagen (null si el jugador cancela).
Future<PickedImage?> pickRunaImage(
  BuildContext context, {
  required String title,
  bool frontCamera = false,
  double maxSide = 1600,
}) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (context) => SafeArea(
      child: Container(
        margin: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: RunaColors.ink2, borderRadius: BorderRadius.circular(22)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
              child: Text(title, style: const TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w700, fontSize: 17, color: Colors.white)),
            ),
            ListTile(
              leading: const Icon(CupertinoIcons.camera_fill, color: RunaColors.gold),
              title: const Text('Tomar foto', style: TextStyle(color: Colors.white)),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(CupertinoIcons.photo_fill_on_rectangle_fill, color: RunaColors.gold),
              title: const Text('Elegir de la galería', style: TextStyle(color: Colors.white)),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ),
  );
  if (source == null) return null;
  try {
    final file = await ImagePicker().pickImage(
      source: source,
      maxWidth: maxSide,
      maxHeight: maxSide,
      imageQuality: 85,
      preferredCameraDevice: frontCamera ? CameraDevice.front : CameraDevice.rear,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    final name = file.name.contains('.') ? file.name : '${file.name}.jpg';
    return PickedImage(bytes, name);
  } on PlatformException {
    if (context.mounted) {
      showRunaSnack(context, 'Permite el acceso a la cámara o a tus fotos en los ajustes del teléfono.', error: true);
    }
    return null;
  }
}

/// Elige y sube la foto del jugador. Devuelve true si se guardó.
Future<bool> pickAndUploadPlayerPhoto(BuildContext context) async {
  final state = RunaScope.of(context);
  final picked = await pickRunaImage(context, title: 'Tu foto de jugador', frontCamera: true, maxSide: 1200);
  if (picked == null || !context.mounted) return false;
  final cropped = await Navigator.of(context).push<Uint8List>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => CropPage(bytes: picked.bytes, aspectRatio: 1)));
  if (cropped == null || !context.mounted) return false;
  try {
    await state.uploadPlayerPhoto(cropped, filename: 'jugador.png');
    HapticFeedback.mediumImpact();
    if (context.mounted) showRunaSnack(context, 'Foto guardada');
    return true;
  } on RunaApiException catch (error) {
    if (context.mounted) showRunaSnack(context, error.message, error: true);
    return false;
  }
}

/// Foto circular del jugador (o sus iniciales mientras no la sube).
class PlayerPhotoAvatar extends StatelessWidget {
  const PlayerPhotoAvatar({super.key, this.size = 64, this.fallback = '?'});

  final double size;
  final String fallback;

  @override
  Widget build(BuildContext context) {
    final photo = RunaScope.of(context).playerPhoto;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: photo == null ? RunaColors.goldGradient : null,
        border: Border.all(color: RunaColors.gold, width: 2),
      ),
      alignment: Alignment.center,
      child: photo == null
          ? Text(fallback, style: TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w700, fontSize: size * 0.36, color: RunaColors.ink))
          : Image.memory(photo, width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true),
    );
  }
}

/// Bloque «Tu foto de jugador» (fondo oscuro): foto actual, requisito y botón para subirla o cambiarla.
class PlayerPhotoPanel extends StatefulWidget {
  const PlayerPhotoPanel({super.key, this.onChanged});

  final VoidCallback? onChanged;

  @override
  State<PlayerPhotoPanel> createState() => _PlayerPhotoPanelState();
}

class _PlayerPhotoPanelState extends State<PlayerPhotoPanel> {
  bool _busy = false;

  Future<void> _pick() async {
    setState(() => _busy = true);
    final saved = await pickAndUploadPlayerPhoto(context);
    if (!mounted) return;
    setState(() => _busy = false);
    if (saved) widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final has = state.hasPlayerPhoto;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: has ? RunaColors.gold.withOpacity(0.35) : const Color(0xffff8a80).withOpacity(0.5)),
      ),
      child: Row(
        children: [
          PlayerPhotoAvatar(size: 62, fallback: state.account.session?.initials ?? '?'),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(has ? 'Tu foto de jugador' : 'Foto de jugador (opcional)', style: const TextStyle(fontWeight: FontWeight.w700, color: Colors.white, fontSize: 15)),
                const SizedBox(height: 3),
                Text(
                  'Opcional: puedes inscribirte sin ella. Si la subes: rostro de frente, bien iluminado y sin gafas oscuras. Solo la ve la organización.',
                  style: TextStyle(fontSize: 12.5, height: 1.35, color: Colors.white.withOpacity(0.7)),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 34,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: RunaColors.gold,
                      side: const BorderSide(color: RunaColors.gold),
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: _busy ? null : _pick,
                    icon: _busy
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: RunaColors.gold))
                        : Icon(has ? CupertinoIcons.arrow_2_circlepath : CupertinoIcons.camera_fill, size: 16),
                    label: Text(has ? 'Cambiar foto' : 'Subir foto'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
