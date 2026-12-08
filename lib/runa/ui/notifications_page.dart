import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../runa_api.dart';
import '../theme.dart';
import 'app_shell.dart';
import 'cards.dart';
import 'friends_page.dart';
import 'links.dart';
import 'squads_page.dart';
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
        toolbarHeight: 64,
        titleSpacing: 18,
        title: const Text('NOTIFICACIONES', maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (unread > 0)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Tooltip(
                  message: 'Marcar todas como leídas',
                  child: IconButton.filledTonal(
                    onPressed: () {
                      state.markAllNoticesRead();
                      state.markActivityRead();
                    },
                    icon: const Icon(CupertinoIcons.checkmark_circle),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: notices.isEmpty && state.activity.items.isEmpty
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
              itemCount: state.activity.items.length + notices.length + (state.signedIn ? 0 : 1),
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, position) {
                // Primero la actividad social (amigos, mensajes, soporte), luego los avisos del torneo.
                final activity = state.activity.items;
                if (position < activity.length) {
                  final item = activity[position];
                  final icon = switch (item.type) {
                    'friend_request' => CupertinoIcons.person_badge_plus_fill,
                    'friend_accepted' => CupertinoIcons.person_2_fill,
                    'message' => CupertinoIcons.chat_bubble_2_fill,
                    'squad_invite' || 'squad' => CupertinoIcons.person_3_fill,
                    _ => CupertinoIcons.chat_bubble_text_fill,
                  };
                  return PageBody(
                    child: Panel(
                      key: ValueKey('activity-${item.id}'),
                      accent: false,
                      padding: const EdgeInsets.all(14),
                      color: item.read ? RunaColors.card : RunaColors.warnSoft,
                      borderColor: item.read ? RunaColors.line : RunaColors.gold.withOpacity(0.5),
                      onTap: () {
                        state.markActivityRead();
                        if (item.type == 'announcement') {
                          final links = RegExp(r'https?://[^\s<>]+').allMatches(item.text)
                              .map((match) => match.group(0)!).toSet();
                          showDialog<void>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: Text(item.title),
                              scrollable: true,
                              content: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SelectableText(item.text),
                                  for (final link in links)
                                    TextButton.icon(
                                      icon: const Icon(Icons.open_in_new),
                                      label: Text('Abrir ${Uri.tryParse(link)?.host ?? 'enlace'}'),
                                      onPressed: () async {
                                        if (!await openExternalLink(link) && dialogContext.mounted) {
                                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                                            const SnackBar(content: Text('No se pudo abrir el enlace.')),
                                          );
                                        }
                                      },
                                    ),
                                ],
                              ),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cerrar')),
                              ],
                            ),
                          );
                        } else if (item.type == 'support') {
                          openSupport(context);
                        } else if (item.type == 'room') {
                          ShellScope.go(context, RunaTab.room);
                        } else if (item.type == 'squad_invite' || item.type == 'squad') {
                          // Invitación a una escuadra o respuesta del invitado: abre Mis escuadras.
                          pushPage(context, const SquadsPage());
                        } else if (item.type == 'reto') {
                          ShellScope.go(context, RunaTab.challenges);
                        } else if (item.playerId > 0) {
                          pushPage(context, PlayerProfilePage(playerId: item.playerId));
                        } else {
                          ShellScope.go(context, RunaTab.friends);
                        }
                      },
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        AppIcon(icon: icon, size: 42, tint: RunaColors.gold),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(item.title, style: Theme.of(context).textTheme.titleSmall),
                            if (item.text.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(item.text, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, height: 1.4, color: RunaColors.muted)),
                              ),
                            if (item.type == 'squad_invite' && item.squadId > 0) _SquadInviteActions(squadId: item.squadId),
                          ]),
                        ),
                        if (!item.read)
                          Container(width: 9, height: 9, decoration: const BoxDecoration(color: RunaColors.danger, shape: BoxShape.circle)),
                      ]),
                    ),
                  );
                }
                final index = position - activity.length;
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
                                      notice.title,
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

/// Aceptar o rechazar una invitación a escuadra desde la misma notificación.
class _SquadInviteActions extends StatefulWidget {
  const _SquadInviteActions({required this.squadId});

  final int squadId;

  @override
  State<_SquadInviteActions> createState() => _SquadInviteActionsState();
}

class _SquadInviteActionsState extends State<_SquadInviteActions> {
  bool _busy = false;
  String? _done;

  Future<void> _answer(bool accept) async {
    final state = RunaScope.of(context);
    final token = state.account.session?.apiToken ?? '';
    if (token.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await state.api.respondInvitation(token, widget.squadId, accept: accept);
      if (!mounted) return;
      setState(() => _done = accept ? '¡Te uniste a la escuadra!' : 'Invitación rechazada');
      showRunaSnack(context, _done!);
      unawaited(state.markActivityRead());
      unawaited(state.refreshAccount());
      if (accept) pushPage(context, const SquadsPage());
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final done = _done;
    if (done != null) {
      return Padding(padding: const EdgeInsets.only(top: 8), child: Text(done, style: const TextStyle(fontWeight: FontWeight.w700, color: RunaColors.ok)));
    }
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton(onPressed: _busy ? null : () => _answer(true), child: Text(_busy ? 'Enviando…' : 'Aceptar')),
        OutlinedButton(onPressed: _busy ? null : () => _answer(false), child: const Text('Rechazar')),
      ]),
    );
  }
}
