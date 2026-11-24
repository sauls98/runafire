import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import 'app_shell.dart';
import 'cards.dart';
import 'widgets.dart';

/// Centro de notificaciones: claves de sala, validación, horarios,
/// resultados y noticias.
class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  String _when(AppNotice notice) {
    final at = notice.at;
    if (at == null) return notice.rawDate;
    final diff = DateTime.now().difference(at);
    if (diff.isNegative) return 'Programado';
    if (diff.inMinutes < 60) return 'Hace ${diff.inMinutes.clamp(1, 59)} min';
    if (diff.inHours < 24) return 'Hace ${diff.inHours} h';
    if (diff.inDays < 7) return 'Hace ${diff.inDays} d';
    return '${at.day.toString().padLeft(2, '0')}/${at.month.toString().padLeft(2, '0')}';
  }

  RunaTab? _targetFor(NoticeKind kind) {
    switch (kind) {
      case NoticeKind.credentials:
      case NoticeKind.validation:
      case NoticeKind.schedule:
        return RunaTab.registration;
      case NoticeKind.result:
        return RunaTab.results;
      case NoticeKind.news:
        return RunaTab.community;
      case NoticeKind.general:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final notices = state.notices;
    final unread = state.unreadNotices;

    return Scaffold(
      appBar: AppBar(
        title: const Text('NOTIFICACIONES'),
        actions: [
          if (unread > 0)
            TextButton(
              onPressed: state.markAllNoticesRead,
              child: const Text('MARCAR LEÍDAS'),
            ),
        ],
      ),
      body: notices.isEmpty
          ? const PageBody(
              padding: EdgeInsets.all(18),
              child: EmptyState(
                icon: CupertinoIcons.bell_slash,
                title: 'Todo al día',
                message: 'Aquí llegarán las claves de sala, la validación de tu inscripción y los resultados.',
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(0, 8, 0, 28),
              itemCount: notices.length + (state.signedIn ? 0 : 1),
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                if (index == notices.length) {
                  return const PageBody(
                    padding: EdgeInsets.fromLTRB(18, 8, 18, 0),
                    child: NoticeBox(
                      icon: CupertinoIcons.lock,
                      title: 'Avisos de tu escuadra',
                      message: 'Ingresa con tu código para recibir claves de sala y validación.',
                    ),
                  );
                }
                final notice = notices[index];
                final read = state.account.isNoticeRead(notice.id);
                final (icon, tone) = noticeStyle(notice.kind);
                final target = _targetFor(notice.kind);
                return PageBody(
                  child: Panel(
                    accent: false,
                    padding: const EdgeInsets.all(14),
                    color: read ? RunaColors.card : RunaColors.warnSoft,
                    borderColor: read ? RunaColors.line : RunaColors.gold.withOpacity(0.5),
                    onTap: () {
                      state.account.markNoticesRead([notice.id]);
                      if (target != null) ShellScope.go(context, target);
                    },
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppIcon(
                          icon: icon,
                          size: 42,
                          soft: tone != TagTone.gold,
                          tint: switch (tone) {
                            TagTone.ok => RunaColors.ok,
                            TagTone.info => RunaColors.info,
                            _ => RunaColors.gold,
                          },
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      notice.title.toUpperCase(),
                                      style: Theme.of(context).textTheme.titleSmall,
                                    ),
                                  ),
                                  if (!read)
                                    Container(
                                      width: 9,
                                      height: 9,
                                      decoration: const BoxDecoration(color: RunaColors.danger, shape: BoxShape.circle),
                                    ),
                                ],
                              ),
                              if (notice.message.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(notice.message, style: const TextStyle(fontSize: 13.5, height: 1.4, color: RunaColors.muted)),
                                ),
                              const SizedBox(height: 6),
                              Text(_when(notice), style: const TextStyle(fontSize: 11.5, color: RunaColors.faint)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
