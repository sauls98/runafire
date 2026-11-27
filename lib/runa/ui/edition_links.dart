import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import 'links.dart';
import 'widgets.dart';

/// Botones a las páginas de la edición en la web: cronograma, partidas, clasificación, ganadores…
/// Cada edición conserva las suyas, también las que ya terminaron.
class EditionWebLinks extends StatelessWidget {
  const EditionWebLinks({super.key, required this.links});

  final List<WebLink> links;

  static const _icons = {
    'Cronograma': CupertinoIcons.calendar,
    'Partidas': CupertinoIcons.game_controller,
    'Clasificación': CupertinoIcons.chart_bar_alt_fill,
    'Ganadores': CupertinoIcons.rosette,
    'Escuadras': CupertinoIcons.person_3_fill,
    'Estadísticas': CupertinoIcons.graph_square,
    'Rivales': CupertinoIcons.flame_fill,
    'Transmisiones': CupertinoIcons.tv,
    'Premios': CupertinoIcons.gift_fill,
    'Reglamento': CupertinoIcons.doc_text_fill,
  };

  @override
  Widget build(BuildContext context) {
    if (links.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        const SectionTitle(title: 'Toda la', accent: 'edición'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final link in links)
              ActionChip(
                avatar: Icon(_icons[link.title] ?? CupertinoIcons.globe, size: 18, color: RunaColors.gold),
                label: Text(link.title),
                backgroundColor: RunaColors.gold.withOpacity(0.18),
                side: BorderSide(color: RunaColors.gold.withOpacity(0.6)),
                onPressed: () async {
                  final ok = await openPhotoDownload(link.url);
                  if (!ok && context.mounted) showRunaSnack(context, 'No se pudo abrir la página.', error: true);
                },
              ),
          ],
        ),
      ],
    );
  }
}
