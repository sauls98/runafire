import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';
import '../theme.dart';
import 'widgets.dart';

class NewsDetailPage extends StatelessWidget {
  const NewsDetailPage({super.key, required this.item});

  final NewsItem item;

  @override
  Widget build(BuildContext context) {
    final paragraphs = item.body.split(RegExp(r'\n\s*\n')).where((p) => p.trim().isNotEmpty).toList();
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 230,
            backgroundColor: RunaColors.ink,
            foregroundColor: Colors.white,
            actions: [
              IconButton(
                tooltip: 'Copiar noticia',
                icon: const Icon(CupertinoIcons.doc_on_doc),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: '${item.title}\n\n${item.body}'));
                  showRunaSnack(context, 'Noticia copiada');
                },
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  RunaImage(asset: item.image, decodeWidth: 1000),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x990d0900), Color(0x000d0900)],
                        stops: [0, 0.4],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: PageBody(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (item.tag.isNotEmpty) Tag(label: item.tag, tone: TagTone.gold),
                      Text(item.dateLabel, style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(item.title.toUpperCase(), style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 6),
                  Container(width: 56, height: 4, color: RunaColors.gold),
                  const SizedBox(height: 16),
                  for (final p in paragraphs) ...[
                    Text(p.trim(), style: Theme.of(context).textTheme.bodyLarge),
                    const SizedBox(height: 14),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
