import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../platform_models.dart';
import '../runa_api.dart';
import '../theme.dart';
import 'feed_pages.dart';
import 'friends_page.dart';
import 'social_plus.dart';
import 'widgets.dart';

// Grupos de chat entre amigos (hasta 30): crear, conversar, sumar amigos, renombrar y salir.

String _token(BuildContext context) => RunaScope.of(context).account.session?.apiToken ?? '';

/// Elegir amigos (para crear un grupo o sumarlos). Devuelve los ids elegidos.
class _FriendPicker extends StatefulWidget {
  const _FriendPicker({required this.title, required this.action, this.exclude = const {}, this.askName = false});

  final String title;
  final String action;
  final Set<int> exclude;
  final bool askName;

  @override
  State<_FriendPicker> createState() => _FriendPickerState();
}

class _FriendPickerState extends State<_FriendPicker> {
  final _name = TextEditingController();
  final _selected = <int>{};
  List<FriendCard>? _friends;
  String? _error;
  bool _busy = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    RunaScope.of(context).api.friends(_token(context)).then((f) {
      if (mounted) setState(() => _friends = f.friends.where((c) => !widget.exclude.contains(c.id)).toList());
    }).catchError((Object e) {
      if (mounted) setState(() => _error = e is RunaApiException ? e.message : 'Sin conexión.');
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (widget.askName && _name.text.trim().length < 2) {
      showRunaSnack(context, 'Ponle nombre al grupo.', error: true);
      return;
    }
    if (_selected.isEmpty) {
      showRunaSnack(context, 'Elige al menos un amigo.', error: true);
      return;
    }
    setState(() => _busy = true);
    Navigator.pop(context, (_name.text.trim(), _selected.toList()));
  }

  @override
  Widget build(BuildContext context) {
    final friends = _friends;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(children: [
        if (widget.askName)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              key: const ValueKey('group-name'),
              controller: _name,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nombre del grupo', hintText: 'Ej.: Entreno Napo, Los del cantón…'),
            ),
          ),
        Expanded(
          child: _error != null
              ? RunaEmpty(emoji: '📡', title: 'Sin conexión', message: _error!)
              : friends == null
                  ? const Center(child: CircularProgressIndicator())
                  : friends.isEmpty
                      ? const RunaEmpty(emoji: '🤝', title: 'Sin amigos para agregar', message: 'Agrega amigos desde Descubrir o desde el perfil de un jugador.')
                      : ListView(children: [
                          for (final f in friends)
                            CheckboxListTile(
                              key: ValueKey('pick-${f.id}'),
                              value: _selected.contains(f.id),
                              onChanged: (v) => setState(() => v == true ? _selected.add(f.id) : _selected.remove(f.id)),
                              secondary: RunaAvatar(name: f.nickname, photo: f.photo, size: 40),
                              title: Text(f.nickname, style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: f.canton.isEmpty ? null : Text(f.canton),
                            ),
                        ]),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const ValueKey('group-submit'),
                onPressed: _busy ? null : _submit,
                child: Text(_selected.isEmpty ? widget.action : '${widget.action} (${_selected.length})'),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Crea un grupo y abre su chat. Devuelve true si se creó.
Future<bool> createChatGroup(BuildContext context) async {
  final picked = await Navigator.of(context).push<(String, List<int>)>(
    MaterialPageRoute(builder: (_) => const _FriendPicker(title: 'Nuevo grupo', action: 'Crear grupo', askName: true)),
  );
  if (picked == null || !context.mounted) return false;
  try {
    final group = await RunaScope.of(context).api.createGroup(_token(context), picked.$1, picked.$2);
    if (!context.mounted) return true;
    HapticFeedback.lightImpact();
    await pushPage(context, GroupChatPage(groupId: group.id, name: group.name));
    return true;
  } on RunaApiException catch (error) {
    if (context.mounted) showRunaSnack(context, error.message, error: true);
    return false;
  }
}

class GroupChatPage extends StatefulWidget {
  const GroupChatPage({super.key, required this.groupId, required this.name});

  final int groupId;
  final String name;

  @override
  State<GroupChatPage> createState() => _GroupChatPageState();
}

class _GroupChatPageState extends State<GroupChatPage> {
  final _input = TextEditingController();
  final List<SquadChatMessage> _messages = [];
  Timer? _poll;
  bool _started = false;
  bool _loaded = false;
  bool _loading = false;
  bool _gone = false;
  int _idle = 0;
  late String _name = widget.name;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _tick();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _input.dispose();
    super.dispose();
  }

  void _tick() async {
    await _fetch();
    if (mounted && !_gone) _poll = Timer(chatPollDelay(_idle), _tick);
  }

  void _wake() {
    _idle = 0;
    _poll?.cancel();
    _poll = Timer(const Duration(seconds: 2), _tick);
  }

  Future<void> _fetch() async {
    if (_loading) return;
    _loading = true;
    try {
      final after = _messages.isEmpty ? 0 : _messages.last.id;
      final fresh = await RunaScope.of(context).api.groupMessages(_token(context), widget.groupId, after: after);
      final news = fresh.where((m) => _messages.every((x) => x.id != m.id)).toList();
      _idle = news.isEmpty ? _idle + 1 : 0;
      if (!mounted) return;
      if (news.any((m) => !m.mine) && _loaded) HapticFeedback.selectionClick();
      if (news.isNotEmpty || !_loaded) {
        setState(() {
          _messages.addAll(news);
          _loaded = true;
        });
      }
    } on RunaApiException catch (error) {
      _idle++;
      if (error.status == 404 && mounted) {
        _gone = true;
        showRunaSnack(context, 'Ya no estás en este grupo.', error: true);
        Navigator.of(context).maybePop();
      }
    } finally {
      _loading = false;
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    try {
      await RunaScope.of(context).api.sendGroupMessage(_token(context), widget.groupId, text);
      HapticFeedback.lightImpact();
      _wake();
      await _fetch();
    } on RunaApiException catch (error) {
      if (mounted) {
        _input.text = text;
        showRunaSnack(context, error.message, error: true);
      }
    }
  }

  Future<void> _openInfo() async {
    final result = await pushPage<Object?>(context, GroupInfoPage(groupId: widget.groupId));
    if (!mounted) return;
    if (result == 'left') {
      _gone = true;
      Navigator.of(context).maybePop();
    } else if (result is String && result.isNotEmpty) {
      setState(() => _name = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final messages = _messages.reversed.toList(growable: false);
    return Scaffold(
      appBar: AppBar(
        title: InkWell(onTap: _openInfo, child: Text('👥 $_name', overflow: TextOverflow.ellipsis)),
        actions: [IconButton(key: const ValueKey('group-info'), tooltip: 'Integrantes', onPressed: _openInfo, icon: const Icon(CupertinoIcons.person_3_fill))],
      ),
      body: Column(children: [
        Expanded(
          child: !_loaded
              ? const SkeletonList(rows: 6, dark: false)
              : messages.isEmpty
                  ? const RunaEmpty(emoji: '👥', title: 'Grupo creado', message: 'Saluden, armen horarios de entreno o compartan jugadas.')
                  : ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                      itemCount: messages.length,
                      itemBuilder: (context, i) {
                        final m = messages[i];
                        final showName = !m.mine && (i == messages.length - 1 || messages[i + 1].nickname != m.nickname || messages[i + 1].mine);
                        final time = m.date == null ? '' : '${m.date!.hour.toString().padLeft(2, '0')}:${m.date!.minute.toString().padLeft(2, '0')}';
                        return Align(
                          alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
                          child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                            if (!m.mine) ...[
                              showName ? RunaAvatar(name: m.nickname, photo: m.photo, size: 28) : const SizedBox(width: 28),
                              const SizedBox(width: 6),
                            ],
                            Container(
                              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.72),
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: m.mine ? RunaColors.gold : RunaColors.card,
                                border: m.mine ? null : Border.all(color: RunaColors.line),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                if (showName) Text(m.nickname, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: RunaColors.goldText)),
                                Text(m.text, style: TextStyle(fontSize: 15, color: m.mine ? RunaColors.ink : RunaColors.text)),
                                if (time.isNotEmpty)
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: Text(time, style: TextStyle(fontSize: 10.5, color: m.mine ? RunaColors.ink.withOpacity(0.6) : RunaColors.muted)),
                                  ),
                              ]),
                            ),
                          ]),
                        );
                      },
                    ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            decoration: const BoxDecoration(color: RunaColors.card, border: Border(top: BorderSide(color: RunaColors.line))),
            child: Row(children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('group-chat-input'),
                  controller: _input,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 1000,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(hintText: 'Mensaje al grupo…', counterText: '', isDense: true),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                tooltip: 'Enviar',
                style: IconButton.styleFrom(backgroundColor: RunaColors.gold, foregroundColor: RunaColors.ink),
                onPressed: _send,
                icon: const Icon(CupertinoIcons.paperplane_fill),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Integrantes del grupo: sumar amigos, renombrar, sacar (si lo creé) y salir.
/// Al cerrar devuelve el nombre nuevo, o 'left' si salí del grupo.
class GroupInfoPage extends StatefulWidget {
  const GroupInfoPage({super.key, required this.groupId});

  final int groupId;

  @override
  State<GroupInfoPage> createState() => _GroupInfoPageState();
}

class _GroupInfoPageState extends State<GroupInfoPage> {
  ChatGroup? _group;
  String? _error;
  bool _started = false;

  int get _meId => _group?.meId ?? 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    try {
      final g = await RunaScope.of(context).api.group(_token(context), widget.groupId);
      if (mounted) setState(() => _group = g);
    } on RunaApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _add() async {
    final g = _group;
    if (g == null) return;
    final picked = await Navigator.of(context).push<(String, List<int>)>(
      MaterialPageRoute(builder: (_) => _FriendPicker(title: 'Agregar al grupo', action: 'Agregar', exclude: {for (final m in g.members) m.id})),
    );
    if (picked == null || !mounted) return;
    try {
      final updated = await RunaScope.of(context).api.addGroupMembers(_token(context), g.id, picked.$2);
      if (mounted) setState(() => _group = updated);
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  Future<void> _rename() async {
    final g = _group;
    if (g == null) return;
    final controller = TextEditingController(text: g.name);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nombre del grupo'),
        content: TextField(controller: controller, autofocus: true, maxLength: 60, textCapitalization: TextCapitalization.sentences),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Guardar')),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.length < 2 || !mounted) return;
    try {
      final updated = await RunaScope.of(context).api.renameGroup(_token(context), g.id, name);
      if (mounted) setState(() => _group = updated);
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  Future<void> _remove(FriendCard member) async {
    final g = _group;
    if (g == null) return;
    final leaving = member.id == _meId;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(leaving ? '¿Salir del grupo?' : '¿Quitar a ${member.nickname}?'),
        content: Text(leaving ? 'Dejarás de ver los mensajes de «${g.name}».' : '${member.nickname} dejará de ver el grupo.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(leaving ? 'Salir' : 'Quitar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final msg = await RunaScope.of(context).api.removeGroupMember(_token(context), g.id, member.id);
      if (!mounted) return;
      showRunaSnack(context, msg);
      if (leaving) {
        Navigator.pop(context, 'left');
      } else {
        await _load();
      }
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = _group;
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (!didPop) Navigator.pop(context, _group?.name ?? '');
      },
      child: Scaffold(
        appBar: AppBar(title: Text(g?.name ?? 'Grupo'), actions: [
          if (g != null) IconButton(tooltip: 'Cambiar nombre', onPressed: _rename, icon: const Icon(CupertinoIcons.pencil)),
        ]),
        body: _error != null
            ? RunaEmpty(emoji: '📡', title: 'No se pudo abrir', message: _error!)
            : g == null
                ? const Center(child: CircularProgressIndicator())
                : ListView(padding: const EdgeInsets.only(bottom: 40), children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                      child: Text('${g.members.length} integrantes · hasta 30', style: const TextStyle(color: RunaColors.muted, fontWeight: FontWeight.w600)),
                    ),
                    ListTile(
                      key: const ValueKey('group-add'),
                      leading: const CircleAvatar(backgroundColor: RunaColors.gold, child: Icon(CupertinoIcons.person_add_solid, color: RunaColors.ink)),
                      title: const Text('Agregar amigos', style: TextStyle(fontWeight: FontWeight.w800)),
                      onTap: g.members.length >= 30 ? null : _add,
                    ),
                    for (final m in g.members)
                      ListTile(
                        leading: RunaAvatar(name: m.nickname, photo: m.photo, size: 42, onTap: m.id == _meId ? null : () => openProfile(context, m)),
                        title: Text(m.id == _meId ? '${m.nickname} (tú)' : m.nickname, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text([if (m.id == g.ownerId) 'Creador', if (m.canton.isNotEmpty) m.canton].join(' · ')),
                        trailing: g.mine && m.id != _meId
                            ? IconButton(tooltip: 'Quitar', icon: const Icon(CupertinoIcons.minus_circle, color: RunaColors.muted), onPressed: () => _remove(m))
                            : null,
                      ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: OutlinedButton.icon(
                        key: const ValueKey('group-leave'),
                        style: OutlinedButton.styleFrom(foregroundColor: const Color(0xffdc2626)),
                        onPressed: () {
                          final me = g.members.where((m) => m.id == _meId).firstOrNull;
                          if (me != null) _remove(me);
                        },
                        icon: const Icon(CupertinoIcons.square_arrow_left),
                        label: const Text('Salir del grupo'),
                      ),
                    ),
                  ]),
      ),
    );
  }
}
