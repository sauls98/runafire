import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../app_state.dart';
import '../runa_api.dart';
import '../theme.dart';
import 'feed_pages.dart';
import 'links.dart';
import 'login_page.dart';
import 'platform_pages.dart';
import 'player_photo.dart';
import 'premium.dart';
import 'widgets.dart';

/// Escuadras armadas en la app: invitaciones (aceptar/rechazar), la escuadra en formación con sus lugares,
/// buscar e invitar jugadores, datos personales para inscribir e inscripción con GPS (mismas reglas del portal).
class SquadsPage extends StatefulWidget {
  const SquadsPage({super.key});

  @override
  State<SquadsPage> createState() => _SquadsPageState();
}

class _SquadsPageState extends State<SquadsPage> {
  SquadOverview? _overview;
  String? _error;
  bool _loading = true;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  String get _token => RunaScope.of(context).account.session?.apiToken ?? '';

  Future<void> _load() async {
    final state = RunaScope.of(context);
    if (_token.isEmpty) {
      setState(() {
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() => _loading = true);
    try {
      final overview = await state.api.squads(_token);
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _error = null;
        _loading = false;
      });
    } on RunaApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    }
  }

  Future<void> _run(Future<void> Function() action, {String? done}) async {
    try {
      await action();
      HapticFeedback.mediumImpact();
      if (done != null && mounted) showRunaSnack(context, done);
      await _load();
      if (mounted) unawaited(RunaScope.of(context).refreshAccount());
    } on RunaApiException catch (error) {
      HapticFeedback.heavyImpact();
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  Future<void> _createSquad() async {
    final name = await showDialog<String>(context: context, builder: (_) => const _NameDialog());
    if (name == null || name.trim().isEmpty || !mounted) return;
    final api = RunaScope.of(context).api;
    await _run(() => api.createSquad(_token, name.trim()), done: 'Escuadra creada. ¡Invita a tus jugadores!');
  }

  @override
  Widget build(BuildContext context) {
    final connected = RunaScope.of(context).account.session?.connected ?? false;
    final overview = _overview;
    return Scaffold(
      backgroundColor: RunaColors.ink,
      body: RefreshIndicator(
        color: RunaColors.ink,
        backgroundColor: RunaColors.gold,
        onRefresh: _load,
        child: CustomScrollView(
          slivers: [
            const SliverToBoxAdapter(child: _SquadHero()),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
              sliver: SliverList.list(children: [
                if (!connected)
                  const _DarkNotice(
                    icon: CupertinoIcons.person_crop_circle_badge_exclam,
                    title: 'Ingresa con Gmail',
                    text: 'Las escuadras viven en tu cuenta del servidor de Runa Fire. Ingresa con tu cuenta de Google para crearlas e invitar.',
                  )
                else if (_loading && overview == null)
                  const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: RunaColors.gold)))
                else if (_error != null && overview == null)
                  _DarkNotice(icon: CupertinoIcons.wifi_exclamationmark, title: 'Sin conexión', text: _error!)
                else if (overview != null) ...[
                  if (!overview.myDataComplete)
                    _DarkNotice(
                      icon: CupertinoIcons.doc_text,
                      title: overview.myMissing.length == 1 && overview.myMissing.first == 'foto' ? 'Sube tu foto para inscribirte' : 'Completa tus datos para inscribirte',
                      text: 'Tu foto, nombres, cédula y fecha de nacimiento son obligatorios. Se guardan de forma privada: los demás jugadores solo ven tu apodo.${overview.myMissing.isEmpty ? '' : ' Falta: ${overview.myMissing.map(_missingLabel).join(', ')}.'}',
                      action: 'Completar mis datos',
                      onAction: () async {
                        final saved = await showPersonalDataSheet(context);
                        if (saved == true) await _load();
                      },
                    ),
                  if (overview.invitations.isNotEmpty) ...[
                    const _SectionLabel('Invitaciones'),
                    for (final invitation in overview.invitations)
                      _InvitationCard(
                        squad: invitation,
                        onAccept: () => _run(() => RunaScope.of(context).api.respondInvitation(_token, invitation.id, accept: true), done: '¡Te uniste a ${invitation.name}!'),
                        onDecline: () => _run(() => RunaScope.of(context).api.respondInvitation(_token, invitation.id, accept: false), done: 'Invitación rechazada'),
                      ),
                  ],
                  const _SectionLabel('Mi escuadra'),
                  if (overview.forming case final squad?)
                    _SquadCard(
                      squad: squad,
                      onInvite: () async {
                        final invited = await showInviteSheet(context, squad);
                        if (invited == true) await _load();
                      },
                      onRemove: (member) => _run(
                        () => RunaScope.of(context).api.removeFromSquad(_token, squad.id, member.playerId),
                        done: member.isMe ? (squad.amCaptain ? 'Escuadra disuelta' : 'Saliste de la escuadra') : 'Jugador quitado',
                      ),
                      onRegister: () async {
                        final done = await showSquadRegisterSheet(context, squad);
                        if (done == true) await _load();
                      },
                      onRemovePending: (pending) => _run(
                        () => RunaScope.of(context).api.removePendingInvite(_token, squad.id, pending.id),
                        done: 'Lugar liberado',
                      ),
                    )
                  else
                    _CreateSquadCard(
                      onCreate: _createSquad,
                      slots: overview.slots,
                      onRebuild: () async {
                        final rebuilt = await showPreviousSquadsSheet(context);
                        if (rebuilt == true) await _load();
                      },
                    ),
                  if (overview.squads.where((s) => s.registered).isNotEmpty) ...[
                    const _SectionLabel('Inscritas'),
                    for (final squad in overview.squads.where((s) => s.registered))
                      _RegisteredCard(
                        squad: squad,
                        onReplace: (member) async {
                          final done = await showReplaceSheet(context, squad, member);
                          if (done == true) await _load();
                        },
                        onCancelReplace: () => _run(() => RunaScope.of(context).api.cancelSquadReplacement(_token, squad.id), done: 'Cambio cancelado'),
                      ),
                  ],
                ],
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta gamer de acceso a «Mis escuadras» (pestaña Inscripción).
class SquadsBanner extends StatelessWidget {
  const SquadsBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('squads-banner'),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SquadsPage())),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: _gamerCard(glow: true),
        child: Row(children: [
          const _HudIcon(CupertinoIcons.person_3_fill, size: 56),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('ESCUADRAS 4V4', style: TextStyle(color: Color(0xffffd56a), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.3)),
              const SizedBox(height: 3),
              const Text('Arma tu escuadra', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
              Text('Invita, acepta invitaciones e inscribe a tu escuadra.', style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13)),
            ]),
          ),
          const Icon(CupertinoIcons.chevron_right, color: RunaColors.gold),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Piezas visuales (estilo gamer: tarjetas oscuras con borde dorado)
// ---------------------------------------------------------------------------

const _cardGradient = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xff2a1f0a), Color(0xff0d0900)]);

BoxDecoration _gamerCard({bool glow = false}) => BoxDecoration(
      gradient: _cardGradient,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: RunaColors.gold.withOpacity(glow ? 0.75 : 0.32)),
      boxShadow: [BoxShadow(color: RunaColors.gold.withOpacity(glow ? 0.28 : 0.12), blurRadius: 24, offset: const Offset(0, 10))],
    );

class _SquadHero extends StatelessWidget {
  const _SquadHero();

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      padding: EdgeInsets.fromLTRB(20, top + 10, 20, 24),
      decoration: const BoxDecoration(
        gradient: RadialGradient(center: Alignment(0.8, -0.6), radius: 1.2, colors: [Color(0xff3b2a08), RunaColors.ink]),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GlassIconButton(icon: CupertinoIcons.back, tooltip: 'Volver', onPressed: () => Navigator.of(context).maybePop()),
              const Spacer(),
              Image.asset(kRunaEmblem, width: 44, height: 44),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              color: RunaColors.gold.withOpacity(0.14),
              border: Border.all(color: RunaColors.gold.withOpacity(0.45)),
            ),
            child: const Text('ESCUADRAS · 4V4', style: TextStyle(color: Color(0xffffd56a), fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
          ),
          const SizedBox(height: 12),
          const Text('Mis escuadras', style: TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -1)),
          const SizedBox(height: 6),
          Text('Crea tu escuadra, invita a tus jugadores y entra a la edición.', style: TextStyle(color: Colors.white.withOpacity(0.72), fontSize: 15, height: 1.4)),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: RunaColors.gold,
              side: BorderSide(color: RunaColors.gold.withOpacity(0.5)),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
            ),
            icon: const Icon(CupertinoIcons.pencil_outline, size: 18),
            label: const Text('Inscribir llenando yo los datos de mis jugadores', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700)),
            onPressed: () => pushPage(context, const CaptainRegisterPage()),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
        child: Text(text.toUpperCase(), style: const TextStyle(color: Color(0xffc9bfa8), fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.4)),
      );
}

class _DarkNotice extends StatelessWidget {
  const _DarkNotice({required this.icon, required this.title, required this.text, this.action, this.onAction});

  final IconData icon;
  final String title;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(18),
      decoration: _gamerCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            _HudIcon(icon),
            const SizedBox(width: 12),
            Expanded(child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 10),
          Text(text, style: TextStyle(color: Colors.white.withOpacity(0.72), height: 1.45)),
          if (action != null && onAction != null) ...[
            const SizedBox(height: 14),
            GradientButton(label: action!, onPressed: onAction),
          ],
        ],
      ),
    );
  }
}

class _HudIcon extends StatelessWidget {
  const _HudIcon(this.icon, {this.size = 42});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.3),
          gradient: const RadialGradient(center: Alignment(-0.4, -1), radius: 1.4, colors: [Color(0xff3a2d10), RunaColors.ink]),
          border: Border.all(color: RunaColors.gold.withOpacity(0.55)),
          boxShadow: [BoxShadow(color: RunaColors.gold.withOpacity(0.25), blurRadius: 14)],
        ),
        child: Icon(icon, color: const Color(0xffffcf4a), size: size * 0.5),
      );
}

class _PlayerAvatar extends StatelessWidget {
  const _PlayerAvatar({required this.name, this.photo, this.dim = false});

  final String name;
  final String? photo;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final initials = name.trim().isEmpty ? '?' : name.trim().substring(0, name.trim().length >= 2 ? 2 : 1).toUpperCase();
    return Opacity(
      opacity: dim ? 0.55 : 1,
      child: Container(
        width: 44,
        height: 44,
        padding: const EdgeInsets.all(2),
        decoration: const BoxDecoration(shape: BoxShape.circle, gradient: RunaColors.goldGradient),
        child: ClipOval(
          child: photo != null && photo!.isNotEmpty
              ? Image(image: CachedNetworkImageProvider(photo!), fit: BoxFit.cover, errorBuilder: (_, __, ___) => _initials(initials))
              : _initials(initials),
        ),
      ),
    );
  }

  Widget _initials(String text) => Container(
        color: RunaColors.ink,
        alignment: Alignment.center,
        child: Text(text, style: const TextStyle(color: RunaColors.gold, fontWeight: FontWeight.w800, fontSize: 14)),
      );
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: color.withOpacity(0.16), borderRadius: BorderRadius.circular(20), border: Border.all(color: color.withOpacity(0.45))),
        child: Text(label, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700)),
      );
}

class _InvitationCard extends StatelessWidget {
  const _InvitationCard({required this.squad, required this.onAccept, required this.onDecline});

  final SquadInfo squad;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  /// Apodo del jugador al que reemplazaría (invitación a una escuadra ya inscrita).
  String? get _replacing {
    final me = squad.members.where((m) => m.isMe && m.replacesId != null).firstOrNull;
    if (me == null) return null;
    final out = squad.members.where((m) => m.playerId == me.replacesId).firstOrNull;
    return out?.nickname ?? 'otro jugador';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: _gamerCard(glow: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const _HudIcon(CupertinoIcons.envelope_badge),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(squad.name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                Text('${squad.captainName.isEmpty ? 'Un capitán' : squad.captainName} te invita · ${squad.accepted}/${squad.slots}',
                    style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13)),
                if (_replacing case final name?)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('Escuadra ya inscrita: entrarías en lugar de $name.', style: const TextStyle(color: RunaColors.gold, fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: GradientButton(label: 'Aceptar', onPressed: onAccept)),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                onPressed: onDecline,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(56),
                  side: BorderSide(color: Colors.white.withOpacity(0.3)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                child: const Text('Rechazar'),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

class _CreateSquadCard extends StatelessWidget {
  const _CreateSquadCard({required this.onCreate, required this.onRebuild, required this.slots});

  final VoidCallback onCreate;
  final VoidCallback onRebuild;
  final int slots;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _gamerCard(),
      child: Column(children: [
        const _HudIcon(CupertinoIcons.person_3_fill, size: 64),
        const SizedBox(height: 14),
        const Text('Arma tu escuadra', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('Serás el capitán. Agrega a tus ${slots - 1} jugadores de una vez; ellos aceptan desde su celular.',
            textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withOpacity(0.72), height: 1.4)),
        const SizedBox(height: 16),
        GradientButton(label: 'Crear escuadra', leading: const Icon(CupertinoIcons.add, color: Colors.white), onPressed: onCreate),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: onRebuild,
          icon: const Icon(CupertinoIcons.arrow_2_circlepath, color: RunaColors.gold),
          label: const Text('Volver a armar una escuadra anterior'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            side: BorderSide(color: RunaColors.gold.withOpacity(0.6)),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
        ),
      ]),
    );
  }
}

class _SquadCard extends StatelessWidget {
  const _SquadCard({required this.squad, required this.onInvite, required this.onRemove, required this.onRegister, required this.onRemovePending});

  final SquadInfo squad;
  final VoidCallback onInvite;
  final ValueChanged<SquadMemberInfo> onRemove;
  final VoidCallback onRegister;
  final ValueChanged<PendingInviteInfo> onRemovePending;

  @override
  Widget build(BuildContext context) {
    final emptySlots = squad.freeSlots;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _gamerCard(glow: squad.readyToRegister),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(squad.name, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.4))),
            _StatusChip(label: '${squad.accepted}/${squad.slots}', color: squad.complete ? const Color(0xff7bd389) : const Color(0xffffcf4a)),
          ]),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: squad.slots == 0 ? 0 : squad.accepted / squad.slots,
              minHeight: 6,
              backgroundColor: Colors.white.withOpacity(0.08),
              valueColor: const AlwaysStoppedAnimation(RunaColors.gold),
            ),
          ),
          const SizedBox(height: 14),
          for (final member in squad.members.where((m) => m.accepted || m.invited))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: [
                _PlayerAvatar(name: member.nickname, photo: member.photo, dim: member.invited),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(child: Text(member.nickname, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                      if (member.isCaptain) ...[
                        const SizedBox(width: 6),
                        const Icon(CupertinoIcons.star_fill, size: 13, color: RunaColors.gold),
                      ],
                    ]),
                    Text(
                      [member.uid, if (member.accepted && !member.hasPlayerPhoto) 'falta su foto' else if (member.accepted && !member.dataComplete) 'faltan sus datos'].where((s) => s.isNotEmpty).join(' · '),
                      style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12),
                    ),
                  ]),
                ),
                _StatusChip(label: member.statusLabel, color: member.accepted ? const Color(0xff7bd389) : const Color(0xffffcf4a)),
                if ((squad.amCaptain && !member.isCaptain) || (member.isMe && !squad.amCaptain))
                  IconButton(
                    tooltip: member.isMe ? 'Salir' : 'Quitar',
                    onPressed: () => onRemove(member),
                    icon: Icon(member.isMe ? CupertinoIcons.square_arrow_right : CupertinoIcons.xmark_circle, color: Colors.white54),
                  ),
              ]),
            ),
          for (final pending in squad.pending)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: [
                _PlayerAvatar(name: pending.nickname, dim: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(pending.nickname, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    Text('${pending.uid} · le llega la invitación al entrar a la app', style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12)),
                  ]),
                ),
                _StatusChip(label: pending.label.isEmpty ? 'Sin app' : pending.label, color: const Color(0xffffcf4a)),
                if (squad.amCaptain)
                  IconButton(
                    tooltip: 'Liberar lugar',
                    onPressed: () => onRemovePending(pending),
                    icon: const Icon(CupertinoIcons.xmark_circle, color: Colors.white54),
                  ),
              ]),
            ),
          for (var i = 0; i < emptySlots; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              height: 48,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white.withOpacity(0.14)),
                color: Colors.white.withOpacity(0.03),
              ),
              alignment: Alignment.center,
              child: Text('Lugar libre', style: TextStyle(color: Colors.white.withOpacity(0.4))),
            ),
          _SquadReadiness(squad: squad),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            key: ValueKey('squad-chat-${squad.id}'),
            style: OutlinedButton.styleFrom(foregroundColor: RunaColors.gold, side: const BorderSide(color: RunaColors.gold)),
            onPressed: () => pushPage(context, SquadChatPage(squadId: squad.id, name: squad.name)),
            icon: const Icon(CupertinoIcons.chat_bubble_2_fill),
            label: const Text('Chat de escuadra'),
          ),
          const SizedBox(height: 6),
          if (squad.canInvite) GradientButton(label: 'Agregar jugadores', leading: const Icon(CupertinoIcons.person_add, color: Colors.white), onPressed: onInvite),
          if (squad.amCaptain && squad.complete) ...[
            const SizedBox(height: 10),
            GradientButton(
              label: squad.readyToRegister ? 'Inscribir escuadra' : 'Faltan datos de algún jugador',
              leading: const Icon(CupertinoIcons.location_solid, color: Colors.white),
              onPressed: squad.readyToRegister ? onRegister : null,
            ),
          ],
          if (squad.amCaptain)
            Center(
              child: TextButton(
                onPressed: () => onRemove(squad.members.firstWhere((m) => m.isMe)),
                child: Text('Disolver escuadra', style: TextStyle(color: Colors.white.withOpacity(0.55))),
              ),
            ),
        ],
      ),
    );
  }
}

/// Alerta antes de inscribir: quién falta (no aceptó, no tiene la app, le faltan datos o la foto).
/// La escuadra no se puede inscribir hasta que todos estén completos.
class _SquadReadiness extends StatelessWidget {
  const _SquadReadiness({required this.squad});

  final SquadInfo squad;

  @override
  Widget build(BuildContext context) {
    if (squad.registered) return const SizedBox.shrink();
    final issues = <String>[
      for (final m in squad.members.where((m) => m.invited)) '${m.nickname}: aún no acepta la invitación',
      for (final p in squad.pending) '${p.nickname}: aún no tiene la app (debe entrar con su ID de Free Fire)',
      for (final m in squad.members.where((m) => m.accepted && !m.hasPlayerPhoto)) '${m.isMe ? 'Tú' : m.nickname}: falta la foto del jugador',
      for (final m in squad.members.where((m) => m.accepted && m.hasPlayerPhoto && !m.dataComplete)) '${m.isMe ? 'Tú' : m.nickname}: faltan nombres, cédula o fecha de nacimiento',
      if (squad.freeSlots > 0) 'Faltan ${squad.freeSlots} ${squad.freeSlots == 1 ? 'jugador' : 'jugadores'} para completar la escuadra',
    ];
    if (issues.isEmpty) {
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: const Color(0xff7bd389).withOpacity(0.12),
          border: Border.all(color: const Color(0xff7bd389).withOpacity(0.5)),
        ),
        child: const Row(children: [
          Icon(CupertinoIcons.checkmark_seal_fill, color: Color(0xff7bd389)),
          SizedBox(width: 10),
          Expanded(child: Text('Todos los jugadores tienen sus datos y su foto: ¡lista para inscribir!', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
        ]),
      );
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: const Color(0xffff8a80).withOpacity(0.12),
        border: Border.all(color: const Color(0xffff8a80).withOpacity(0.55)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(CupertinoIcons.exclamationmark_triangle_fill, color: Color(0xffff8a80), size: 20),
          SizedBox(width: 8),
          Expanded(child: Text('Aún no se puede inscribir', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
        ]),
        const SizedBox(height: 6),
        for (final issue in issues)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text('• $issue', style: TextStyle(color: Colors.white.withOpacity(0.82), fontSize: 13, height: 1.3)),
          ),
        const SizedBox(height: 6),
        Text('Cada jugador completa sus datos y su foto desde su propio perfil en la app. Se actualiza solo al deslizar hacia abajo.',
            style: TextStyle(color: Colors.white.withOpacity(0.55), fontSize: 12)),
      ]),
    );
  }
}

class _RegisteredCard extends StatelessWidget {
  const _RegisteredCard({required this.squad, required this.onReplace, required this.onCancelReplace});

  final SquadInfo squad;
  final ValueChanged<SquadMemberInfo> onReplace;
  final VoidCallback onCancelReplace;

  @override
  Widget build(BuildContext context) {
    final changes = squad.changes;
    final nickOf = {for (final m in squad.members) m.playerId: m.nickname};
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: _gamerCard(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const _HudIcon(CupertinoIcons.checkmark_seal_fill),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(squad.name, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
              Text('Inscrita · código ${squad.trackingCode ?? '—'}', style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13)),
            ]),
          ),
          if (changes != null) _StatusChip(label: 'Cambios ${changes.left}/${changes.max}', color: changes.left > 0 ? RunaColors.gold : Colors.white54),
        ]),
        const SizedBox(height: 12),
        for (final member in squad.members.where((m) => m.accepted || m.invited))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              _PlayerAvatar(name: member.nickname, photo: member.photo, dim: member.invited),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: Text(member.nickname, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                    if (member.isCaptain) ...[const SizedBox(width: 6), const Icon(CupertinoIcons.star_fill, size: 13, color: RunaColors.gold)],
                  ]),
                  Text(
                    member.invited && member.replacesId != null
                        ? 'Entra por ${nickOf[member.replacesId] ?? 'otro jugador'} · esperando que acepte'
                        : member.uid,
                    style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12),
                  ),
                ]),
              ),
              if (squad.amCaptain && member.accepted && !member.isCaptain && (changes?.canChange ?? false))
                TextButton.icon(
                  key: ValueKey('replace-${member.playerId}'),
                  onPressed: () => onReplace(member),
                  icon: const Icon(CupertinoIcons.arrow_2_squarepath, size: 16, color: RunaColors.gold),
                  label: const Text('Cambiar', style: TextStyle(color: RunaColors.gold, fontWeight: FontWeight.w700)),
                )
              else if (member.invited)
                const _StatusChip(label: 'Invitado', color: Color(0xffffcf4a)),
            ]),
          ),
        if (changes != null && squad.amCaptain) ...[
          Text(changes.note, style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12, height: 1.3)),
          if (changes.waiting)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: onCancelReplace, child: const Text('Cancelar cambio pendiente', style: TextStyle(color: RunaColors.gold))),
            ),
        ],
        if (squad.banner != null) ...[
          const SizedBox(height: 14),
          _BannerSection(banner: squad.banner!),
        ],
      ]),
    );
  }
}

Future<bool?> showReplaceSheet(BuildContext context, SquadInfo squad, SquadMemberInfo outgoing) => showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ReplaceSheet(squad: squad, outgoing: outgoing),
    );

/// El capitán elige al jugador que entra en lugar de [outgoing]; el cambio se hace cuando el nuevo acepta.
class _ReplaceSheet extends StatefulWidget {
  const _ReplaceSheet({required this.squad, required this.outgoing});

  final SquadInfo squad;
  final SquadMemberInfo outgoing;

  @override
  State<_ReplaceSheet> createState() => _ReplaceSheetState();
}

class _ReplaceSheetState extends State<_ReplaceSheet> {
  final _query = TextEditingController();
  Timer? _debounce;
  List<PlayerHit> _hits = const [];
  bool _searching = false;
  bool _sending = false;
  String? _message;
  PlayerHit? _chosen;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _search(value.trim()));
  }

  Future<void> _search(String value) async {
    if (value.length < 3) {
      setState(() {
        _hits = const [];
        _message = 'Escribe al menos 3 letras del apodo o el ID de Free Fire.';
      });
      return;
    }
    final state = RunaScope.of(context);
    setState(() => _searching = true);
    try {
      final result = await state.api.searchPlayers(state.account.session?.apiToken ?? '', value);
      if (!mounted) return;
      final inSquad = widget.squad.members.map((m) => m.playerId).toSet();
      setState(() {
        _hits = result.players.where((p) => !inSquad.contains(p.id)).toList();
        _message = _hits.isEmpty ? 'No encontramos jugadores con la app. El que entra debe tener la app, su ID, sus datos y su foto.' : null;
        _searching = false;
      });
    } on RunaApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _message = error.message;
        _searching = false;
      });
    }
  }

  Future<void> _send() async {
    final chosen = _chosen;
    if (chosen == null || _sending) return;
    final state = RunaScope.of(context);
    setState(() => _sending = true);
    try {
      await state.api.replaceSquadMember(state.account.session?.apiToken ?? '', widget.squad.id, outgoingId: widget.outgoing.playerId, incomingId: chosen.id);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      showRunaSnack(context, 'Invitamos a ${chosen.nickname}. El cambio se hace cuando acepte.');
      Navigator.pop(context, true);
    } on RunaApiException catch (error) {
      if (mounted) {
        setState(() => _sending = false);
        showRunaSnack(context, error.message, error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.squad.changes?.left ?? 0;
    return _sheetFrame(
      context,
      title: 'Cambiar a ${widget.outgoing.nickname}',
      subtitle: 'Elige quién entra en su lugar. Te ${left == 1 ? 'queda 1 cambio' : 'quedan $left cambios'}. '
          'El cambio se hace cuando el nuevo jugador acepte; si rechaza, no se gasta el cambio.',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _query,
            autofocus: true,
            style: const TextStyle(color: Colors.white),
            decoration: _darkInput('Apodo o ID de Free Fire', icon: CupertinoIcons.search),
            onChanged: _onChanged,
          ),
          const SizedBox(height: 12),
          if (_searching) const LinearProgressIndicator(color: RunaColors.gold, backgroundColor: Colors.transparent),
          if (_message != null) Padding(padding: const EdgeInsets.all(8), child: Text(_message!, style: TextStyle(color: Colors.white.withOpacity(0.65)))),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final player in _hits)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: () => setState(() => _chosen = player),
                  leading: _PlayerAvatar(name: player.nickname, photo: player.photo),
                  title: Text(player.nickname, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  subtitle: Text([player.uid, player.canton].where((s) => s.isNotEmpty).join(' · '), style: TextStyle(color: Colors.white.withOpacity(0.6))),
                  trailing: Icon(
                    _chosen?.id == player.id ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
                    color: _chosen?.id == player.id ? RunaColors.gold : Colors.white38,
                    size: 28,
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          GradientButton(
            label: _sending ? 'Enviando…' : (_chosen == null ? 'Elige al jugador que entra' : 'Invitar a ${_chosen!.nickname}'),
            leading: const Icon(CupertinoIcons.arrow_2_squarepath, color: Colors.white),
            onPressed: _chosen == null || _sending ? null : _send,
          ),
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar', style: TextStyle(color: RunaColors.gold))),
        ],
      ),
    );
  }
}

/// Banner oficial de la escuadra: la imagen publicada (toca para verla completa) o en qué paso va.
class _BannerSection extends StatelessWidget {
  const _BannerSection({required this.banner});

  final SquadBanner banner;

  @override
  Widget build(BuildContext context) {
    if (banner.published) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('BANNER OFICIAL', style: TextStyle(color: RunaColors.gold.withOpacity(0.9), fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.8)),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () => pushPage(context, ZoomImagePage(url: banner.fullImage ?? banner.image!)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Image(
                image: CachedNetworkImageProvider(banner.image!),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(color: Colors.white10, alignment: Alignment.center, child: const Icon(CupertinoIcons.photo, color: Colors.white38)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text('Toca para verlo completo.', style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12)),
      ]);
    }
    final (icon, text) = switch (banner.state) {
      'esperando_fotos' => (
          CupertinoIcons.camera_fill,
          banner.uploadLink != null
              ? 'Envía las fotos de tu escuadra para que hagamos su banner oficial.'
              : 'Tu capitán debe enviar las fotos de la escuadra para el banner oficial.'
        ),
      'en_proceso' => (CupertinoIcons.paintbrush_fill, 'Recibimos las fotos: estamos preparando el banner oficial. Aquí aparecerá cuando lo publiquemos.'),
      _ => (CupertinoIcons.photo_on_rectangle, 'Cuando la escuadra sea aprobada, te pediremos las fotos para su banner oficial.'),
    };
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: RunaColors.gold.withOpacity(0.10), borderRadius: BorderRadius.circular(14), border: Border.all(color: RunaColors.gold.withOpacity(0.35))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: RunaColors.gold, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.35))),
        ]),
        if (banner.uploadLink != null) ...[
          const SizedBox(height: 10),
          GradientButton(
            label: 'Enviar fotos para el banner',
            leading: const Icon(CupertinoIcons.camera_fill, color: Colors.white),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final ok = await openExternalLink(banner.uploadLink!);
              if (!ok) messenger.showSnackBar(const SnackBar(content: Text('No se pudo abrir el enlace.')));
            },
          ),
        ],
      ]),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog();

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Nombre de la escuadra'),
        content: TextField(
          controller: _controller,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(hintText: 'Ej. Los Jaguares'),
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, _controller.text), child: const Text('Crear')),
        ],
      );
}

// ---------------------------------------------------------------------------
// Hojas: buscar e invitar · datos personales · inscribir con GPS
// ---------------------------------------------------------------------------

Widget _sheetFrame(BuildContext context, {required String title, required String subtitle, required Widget child}) {
  return Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: Container(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
      decoration: BoxDecoration(
        gradient: _cardGradient,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: RunaColors.gold.withOpacity(0.4)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 40, height: 5, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(3)))),
            const SizedBox(height: 14),
            Text(title, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(subtitle, style: TextStyle(color: Colors.white.withOpacity(0.7), height: 1.4)),
            const SizedBox(height: 14),
            Flexible(child: child),
          ],
        ),
      ),
    ),
  );
}

InputDecoration _darkInput(String label, {IconData? icon, String? hint}) => InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: icon == null ? null : Icon(icon, color: RunaColors.gold),
      labelStyle: TextStyle(color: Colors.white.withOpacity(0.7)),
      hintStyle: TextStyle(color: Colors.white.withOpacity(0.35)),
      filled: true,
      fillColor: Colors.white.withOpacity(0.06),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.white.withOpacity(0.15))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: RunaColors.gold)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xffff8a80))),
      focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xffff8a80))),
    );

Future<bool?> showInviteSheet(BuildContext context, SquadInfo squad) => showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _InviteSheet(squad: squad),
    );

class _InviteSheet extends StatefulWidget {
  const _InviteSheet({required this.squad});

  final SquadInfo squad;

  @override
  State<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<_InviteSheet> {
  final _query = TextEditingController();
  Timer? _debounce;
  PlayerSearchResult _results = const PlayerSearchResult();
  bool _searching = false;
  bool _sending = false;
  String? _message;

  /// Selección acumulada (se conserva entre búsquedas): jugadores de la app, de la base sin app e IDs a mano.
  final Map<int, String> _players = {};
  final Map<int, String> _refs = {};
  final Map<String, String> _gameIds = {};

  int get _selected => _players.length + _refs.length + _gameIds.length;

  /// «Sugeridos para tu escuadra»: compatibles que buscan escuadra (roles que complementan, cerca, activos).
  List<DiscoverCard> _suggested = const [];
  bool _suggestStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_suggestStarted) return;
    _suggestStarted = true;
    final state = RunaScope.of(context);
    state.api.squadSuggestions(state.account.session?.apiToken ?? '').then((list) {
      if (mounted) setState(() => _suggested = list);
    }).catchError((Object _) {});
  }
  int get _free => widget.squad.freeSlots;
  bool get _full => _selected >= _free;

  /// Lo escrito es un ID de Free Fire completo (6 a 13 números).
  String? get _typedId {
    final digits = _query.text.replaceAll(RegExp(r'\D'), '');
    return digits.length >= 6 && digits.length <= 13 && digits.length == _query.text.trim().length ? digits : null;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _search(value.trim()));
  }

  Future<void> _search(String value) async {
    if (value.length < 3) {
      setState(() {
        _results = const PlayerSearchResult();
        _message = 'Escribe al menos 3 letras del apodo o el ID de Free Fire.';
      });
      return;
    }
    final state = RunaScope.of(context);
    setState(() => _searching = true);
    try {
      final hits = await state.api.searchPlayers(state.account.session?.apiToken ?? '', value);
      if (!mounted) return;
      setState(() {
        _results = hits;
        _message = hits.isEmpty && _typedId == null ? 'No encontramos a nadie con ese apodo. Si sabes su ID de Free Fire, escríbelo completo.' : null;
        _searching = false;
      });
    } on RunaApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _message = error.message;
        _searching = false;
      });
    }
  }

  void _toggle<K>(Map<K, String> map, K key, String label) {
    setState(() {
      if (map.containsKey(key)) {
        map.remove(key);
      } else if (!_full) {
        map[key] = label;
        HapticFeedback.selectionClick();
      } else {
        showRunaSnack(context, 'La escuadra solo tiene $_free ${_free == 1 ? 'lugar libre' : 'lugares libres'}.', error: true);
      }
    });
  }

  Future<void> _send() async {
    if (_selected == 0 || _sending) return;
    final state = RunaScope.of(context);
    setState(() => _sending = true);
    try {
      final result = await state.api.inviteMany(
        state.account.session?.apiToken ?? '',
        widget.squad.id,
        players: _players.keys.toList(),
        refs: _refs.keys.toList(),
        gameIds: [for (final e in _gameIds.entries) {'uid': e.key, 'apodo': e.value}],
      );
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      final text = result.added == 1 ? '1 jugador agregado a ${widget.squad.name}' : '${result.added} jugadores agregados a ${widget.squad.name}';
      showRunaSnack(context, result.warnings.isEmpty ? text : '$text. ${result.warnings.join(' · ')}');
      Navigator.pop(context, true);
    } on RunaApiException catch (error) {
      if (mounted) {
        setState(() => _sending = false);
        showRunaSnack(context, error.message, error: true);
      }
    }
  }

  Widget _selectTile({required bool selected, required Widget leading, required String title, required String subtitle, required VoidCallback onTap, String? badge}) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: leading,
      title: Row(children: [
        Flexible(child: Text(title, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
        if (badge != null) ...[const SizedBox(width: 6), _StatusChip(label: badge, color: const Color(0xffffcf4a))],
      ]),
      subtitle: Text(subtitle, style: TextStyle(color: Colors.white.withOpacity(0.6))),
      trailing: Icon(
        selected ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
        color: selected ? RunaColors.gold : Colors.white38,
        size: 28,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final typedId = _typedId;
    final typedIdKnown = typedId != null && _results.isEmpty;
    return _sheetFrame(
      context,
      title: 'Agregar jugadores',
      subtitle: 'Busca en toda la base por apodo o ID de Free Fire y marca a todos los que quieras ($_free ${_free == 1 ? 'lugar libre' : 'lugares libres'}). '
          'Quien aún no tiene la app queda con su lugar reservado y recibe la invitación al entrar con su ID.',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _query,
            autofocus: true,
            style: const TextStyle(color: Colors.white),
            decoration: _darkInput('Apodo o ID de Free Fire', icon: CupertinoIcons.search),
            onChanged: _onChanged,
          ),
          const SizedBox(height: 12),
          if (_searching) const LinearProgressIndicator(color: RunaColors.gold, backgroundColor: Colors.transparent),
          if (_message != null) Padding(padding: const EdgeInsets.all(8), child: Text(_message!, style: TextStyle(color: Colors.white.withOpacity(0.65)))),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                if (_results.isEmpty && _suggested.isNotEmpty) ...[
                  const _SectionLabel('Sugeridos para tu escuadra'),
                  for (final s in _suggested)
                    _selectTile(
                      selected: _players.containsKey(s.card.id),
                      leading: _PlayerAvatar(name: s.card.nickname, photo: s.card.photo),
                      title: s.card.nickname,
                      subtitle: [if (s.compatibility > 0) '${s.compatibility}% compatible', ...s.reasons.take(2)].join(' · '),
                      badge: s.profile.lookingNow ? 'Busca ya' : null,
                      onTap: () => _toggle(_players, s.card.id, s.card.nickname),
                    ),
                ],
                if (_results.players.isNotEmpty) const _SectionLabel('En la app'),
                for (final player in _results.players)
                  _selectTile(
                    selected: _players.containsKey(player.id),
                    leading: _PlayerAvatar(name: player.nickname, photo: player.photo),
                    title: player.nickname,
                    subtitle: [player.uid, player.canton].where((s) => s.isNotEmpty).join(' · '),
                    onTap: () => _toggle(_players, player.id, player.nickname),
                  ),
                if (_results.withoutApp.isNotEmpty) const _SectionLabel('De ediciones anteriores · sin app'),
                for (final player in _results.withoutApp)
                  _selectTile(
                    selected: _refs.containsKey(player.ref),
                    leading: _PlayerAvatar(name: player.nickname, dim: true),
                    title: player.nickname,
                    subtitle: [player.uid, if (player.squad.isNotEmpty) 'jugó en ${player.squad}'].join(' · '),
                    badge: 'Sin app',
                    onTap: () => _toggle(_refs, player.ref, player.nickname),
                  ),
                if (typedIdKnown)
                  _selectTile(
                    selected: _gameIds.containsKey(typedId),
                    leading: const _HudIcon(CupertinoIcons.number),
                    title: 'ID $typedId',
                    subtitle: 'Reservar su lugar: le llega la invitación al entrar a la app con este ID.',
                    onTap: () => _toggle(_gameIds, typedId, ''),
                  ),
              ],
            ),
          ),
          if (_selected > 0) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final name in [..._players.values, ..._refs.values, ..._gameIds.entries.map((e) => e.value.isEmpty ? 'ID ${e.key}' : e.value)])
                _StatusChip(label: name, color: RunaColors.gold),
            ]),
          ],
          const SizedBox(height: 12),
          GradientButton(
            label: _sending ? 'Agregando…' : (_selected == 0 ? 'Marca a tus jugadores' : 'Agregar $_selected ${_selected == 1 ? 'jugador' : 'jugadores'}'),
            leading: const Icon(CupertinoIcons.person_3_fill, color: Colors.white),
            onPressed: _selected == 0 || _sending ? null : _send,
          ),
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar', style: TextStyle(color: RunaColors.gold))),
        ],
      ),
    );
  }
}

Future<bool?> showPreviousSquadsSheet(BuildContext context) => showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _PreviousSquadsSheet(),
    );

/// «Volver a armar una escuadra anterior»: la misma escuadra de otra edición con un toque.
class _PreviousSquadsSheet extends StatefulWidget {
  const _PreviousSquadsSheet();

  @override
  State<_PreviousSquadsSheet> createState() => _PreviousSquadsSheetState();
}

class _PreviousSquadsSheetState extends State<_PreviousSquadsSheet> {
  List<PreviousSquad>? _squads;
  String? _error;
  int? _busy;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final state = RunaScope.of(context);
    state.api.previousSquads(state.account.session?.apiToken ?? '').then((squads) {
      if (mounted) setState(() => _squads = squads);
    }).catchError((Object error) {
      if (mounted) setState(() => _error = error is RunaApiException ? error.message : error.toString());
    });
  }

  Future<void> _rebuild(PreviousSquad squad) async {
    final state = RunaScope.of(context);
    setState(() => _busy = squad.registrationId);
    try {
      final result = await state.api.rebuildSquad(state.account.session?.apiToken ?? '', squad.registrationId);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      final waiting = result.squad.pending.length;
      showRunaSnack(context, '¡${result.squad.name} lista! Invitamos a tus jugadores${waiting > 0 ? '; $waiting aún no tienen la app (su lugar queda reservado)' : ''}.');
      Navigator.pop(context, true);
    } on RunaApiException catch (error) {
      if (!mounted) return;
      setState(() => _busy = null);
      showRunaSnack(context, error.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final squads = _squads;
    return _sheetFrame(
      context,
      title: 'Mis escuadras anteriores',
      subtitle: 'Elige una y la volvemos a armar: mismo nombre e invitación para todos sus jugadores.',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null)
            Padding(padding: const EdgeInsets.all(8), child: Text(_error!, style: TextStyle(color: Colors.white.withOpacity(0.7))))
          else if (squads == null)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: RunaColors.gold)))
          else if (squads.isEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text('No encontramos escuadras anteriores con tu ID de Free Fire. Crea una nueva e invita a tus jugadores.',
                  style: TextStyle(color: Colors.white.withOpacity(0.7), height: 1.4)),
            )
          else
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (final squad in squads)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: _gamerCard(),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(squad.name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                      if (squad.tournament.isNotEmpty) Text(squad.tournament, style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12.5)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final member in squad.members)
                          _StatusChip(
                            label: member.isMe ? '${member.nickname} (tú)' : member.nickname,
                            color: member.hasApp || member.isMe ? const Color(0xff7bd389) : const Color(0xffffcf4a),
                          ),
                      ]),
                      const SizedBox(height: 12),
                      GradientButton(
                        label: _busy == squad.registrationId ? 'Armando…' : 'Volver a armarla',
                        leading: const Icon(CupertinoIcons.arrow_2_circlepath, color: Colors.white),
                        onPressed: _busy == null ? () => _rebuild(squad) : null,
                      ),
                    ]),
                  ),
              ]),
            ),
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cerrar', style: TextStyle(color: RunaColors.gold))),
        ],
      ),
    );
  }
}

String _missingLabel(String key) => switch (key) {
      'id_juego' => 'ID de Free Fire',
      'apodo' => 'apodo',
      'nombres' => 'nombres',
      'apellidos' => 'apellidos',
      'cedula' => 'cédula',
      'fecha_nacimiento' => 'fecha de nacimiento',
      'foto' => 'foto',
      _ => key,
    };

/// Abre la inscripción de escuadras (la única vía real): con sesión, «Mis escuadras»; sin sesión, el ingreso.
void openSquadRegistration(BuildContext context) {
  final connected = RunaScope.of(context).account.session?.connected ?? false;
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => connected ? const SquadsPage() : const LoginPage()));
}

Future<bool?> showPersonalDataSheet(BuildContext context) => showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _PersonalDataSheet(),
    );

class _PersonalDataSheet extends StatefulWidget {
  const _PersonalDataSheet();

  @override
  State<_PersonalDataSheet> createState() => _PersonalDataSheetState();
}

class _PersonalDataSheetState extends State<_PersonalDataSheet> {
  final _form = GlobalKey<FormState>();
  final _names = TextEditingController();
  final _lastNames = TextEditingController();
  final _cedula = TextEditingController();
  DateTime? _birth;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _names.dispose();
    _lastNames.dispose();
    _cedula.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birth ?? DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1950),
      lastDate: now,
      helpText: 'Fecha de nacimiento',
    );
    if (picked != null) setState(() => _birth = picked);
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false) || _birth == null) {
      setState(() => _error = _birth == null ? 'Elige tu fecha de nacimiento.' : null);
      return;
    }
    final state = RunaScope.of(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    String two(int v) => v.toString().padLeft(2, '0');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await state.api.updatePersonalData(
        state.account.session?.apiToken ?? '',
        firstNames: _names.text.trim(),
        lastNames: _lastNames.text.trim(),
        cedula: _cedula.text.trim(),
        birthDate: '${_birth!.year}-${two(_birth!.month)}-${two(_birth!.day)}',
      );
      HapticFeedback.mediumImpact();
      navigator.pop(true);
      messenger.showSnackBar(const SnackBar(content: Text('Datos guardados de forma segura')));
    } on RunaApiException catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    String? required(String? v) => (v ?? '').trim().isEmpty ? 'Campo obligatorio' : null;
    return _sheetFrame(
      context,
      title: 'Mis datos para inscribir',
      subtitle: 'Se guardan cifrados en el servidor y solo tú los ves. Los demás jugadores solo ven tu apodo.',
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PlayerPhotoPanel(),
              const SizedBox(height: 14),
              TextFormField(controller: _names, style: const TextStyle(color: Colors.white), decoration: _darkInput('Nombres', icon: CupertinoIcons.person), validator: required),
              const SizedBox(height: 10),
              TextFormField(controller: _lastNames, style: const TextStyle(color: Colors.white), decoration: _darkInput('Apellidos', icon: CupertinoIcons.person_2), validator: required),
              const SizedBox(height: 10),
              TextFormField(
                controller: _cedula,
                style: const TextStyle(color: Colors.white),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                decoration: _darkInput('Cédula', icon: CupertinoIcons.creditcard),
                validator: (v) => (v ?? '').length != 10 ? 'La cédula tiene 10 números' : null,
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(16),
                child: InputDecorator(
                  decoration: _darkInput('Fecha de nacimiento', icon: CupertinoIcons.calendar),
                  child: Text(
                    _birth == null ? 'Elegir fecha' : '${_birth!.day.toString().padLeft(2, '0')}/${_birth!.month.toString().padLeft(2, '0')}/${_birth!.year}',
                    style: TextStyle(color: _birth == null ? Colors.white54 : Colors.white),
                  ),
                ),
              ),
              if (_error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error!, style: const TextStyle(color: Color(0xffff8a80)))),
              const SizedBox(height: 16),
              GradientButton(label: 'Guardar mis datos', busy: _busy, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}

Future<bool?> showSquadRegisterSheet(BuildContext context, SquadInfo squad) => showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RegisterSheet(squad: squad),
    );

class _RegisterSheet extends StatefulWidget {
  const _RegisterSheet({required this.squad});

  final SquadInfo squad;

  @override
  State<_RegisterSheet> createState() => _RegisterSheetState();
}

class _RegisterSheetState extends State<_RegisterSheet> {
  RegistrationWindowInfo? _window;
  CantonOption? _canton;
  final _phone = TextEditingController();
  bool _terms = false;
  bool _busy = false;
  String? _status;
  String? _error;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final state = RunaScope.of(context);
    _phone.text = state.account.profile?.phone ?? '';
    state.api.registrationWindow().then((window) {
      if (mounted) setState(() => _window = window);
    }).catchError((Object error) {
      if (mounted) setState(() => _error = error.toString());
    });
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<Position> _position() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const RunaApiException('Activa el GPS de tu celular para verificar tu cantón.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw const RunaApiException('Necesitamos tu ubicación para confirmar el cantón que representas.');
    }
    return Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high, timeLimit: const Duration(seconds: 20));
  }

  Future<void> _submit() async {
    final canton = _canton;
    final gps = _window?.locationRequired ?? true;
    if (canton == null || !_terms || !RegExp(r'^09\d{8}$').hasMatch(_phone.text.trim())) {
      setState(() => _error = 'Elige tu cantón, escribe un celular 09XXXXXXXX y acepta las condiciones.');
      return;
    }
    final state = RunaScope.of(context);
    final token = state.account.session?.apiToken ?? '';
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
      _status = gps ? 'Leyendo tu GPS…' : 'Inscribiendo la escuadra…';
    });
    try {
      String? locationToken;
      if (gps) {
        final position = await _position();
        if (!mounted) return;
        setState(() => _status = 'Verificando tu cantón…');
        locationToken = await state.api.verifyLocation(token, cantonId: canton.id, latitude: position.latitude, longitude: position.longitude, accuracy: position.accuracy, altitude: position.altitude, speed: position.speed);
        if (!mounted) return;
      }
      setState(() => _status = 'Inscribiendo la escuadra…');
      final squad = await state.api.registerSquad(token, widget.squad.id, cantonId: canton.id, locationToken: locationToken, phone: _phone.text.trim());
      HapticFeedback.heavyImpact();
      unawaited(state.refreshAccount());
      navigator.pop(true);
      messenger.showSnackBar(SnackBar(content: Text('¡${squad.name} inscrita! Código ${squad.trackingCode ?? ''}')));
    } on RunaApiException catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = null;
          _error = error.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = null;
          _error = 'No pudimos leer tu ubicación. Sal a un lugar abierto e inténtalo de nuevo.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final window = _window;
    return _sheetFrame(
      context,
      title: 'Inscribir ${widget.squad.name}',
      subtitle: (window?.locationRequired ?? true)
          ? 'El GPS confirma tu cantón y se usan los datos guardados de cada jugador.'
          : 'Elige el cantón que representa tu escuadra; se usan los datos guardados de cada jugador.',
      child: SingleChildScrollView(
        child: window == null
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Center(child: _error == null ? const CircularProgressIndicator(color: RunaColors.gold) : Text(_error!, style: const TextStyle(color: Color(0xffff8a80)))),
              )
            : !window.open
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text('Las inscripciones no están abiertas ahora. Te avisaremos cuando abra la próxima edición.',
                        style: TextStyle(color: Colors.white.withOpacity(0.8), height: 1.4)),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<CantonOption>(
                        value: _canton,
                        dropdownColor: const Color(0xff1d1a12),
                        style: const TextStyle(color: Colors.white),
                        decoration: _darkInput('Cantón que representas', icon: CupertinoIcons.location),
                        items: [for (final c in window.cantons) DropdownMenuItem(value: c, child: Text(c.name))],
                        onChanged: (value) => setState(() => _canton = value),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _phone,
                        style: const TextStyle(color: Colors.white),
                        keyboardType: TextInputType.phone,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                        decoration: _darkInput('Celular del capitán', icon: CupertinoIcons.phone, hint: '09XXXXXXXX'),
                      ),
                      CheckboxListTile(
                        value: _terms,
                        onChanged: (v) => setState(() => _terms = v ?? false),
                        activeColor: RunaColors.gold,
                        checkColor: RunaColors.ink,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text('He leído y acepto los Términos y condiciones, el Reglamento del torneo y la Política de privacidad (tratamiento de datos de toda la escuadra).',
                            style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 14, height: 1.3)),
                      ),
                      // Enlaces a cada documento antes de aceptar.
                      Wrap(spacing: 4, children: [
                        for (final doc in const [
                          ('Términos y condiciones', '/inscripcion/terminos-y-condiciones'),
                          ('Reglamento', '/reglamento'),
                          ('Privacidad', '/privacidad'),
                        ])
                          TextButton.icon(
                            style: TextButton.styleFrom(foregroundColor: RunaColors.gold, padding: const EdgeInsets.symmetric(horizontal: 8), visualDensity: VisualDensity.compact),
                            icon: const Icon(CupertinoIcons.doc_text, size: 16),
                            label: Text(doc.$1, style: const TextStyle(fontSize: 13, decoration: TextDecoration.underline, decorationColor: RunaColors.gold)),
                            onPressed: () => openPortalPage(doc.$2),
                          ),
                      ]),
                      if (!_terms)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text('Debes aceptar los términos y condiciones para enviar la inscripción.', style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12)),
                        ),
                      if (window.paymentRequired)
                        Container(
                          margin: const EdgeInsets.only(top: 6, bottom: 4),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: RunaColors.gold.withOpacity(0.12), borderRadius: BorderRadius.circular(14), border: Border.all(color: RunaColors.gold.withOpacity(0.4))),
                          child: Text(
                            'Inscripción de pago${window.fee.isEmpty ? '' : ': \$${window.fee} por escuadra'}. Después de inscribirte envía el comprobante en «Mi inscripción»; la escuadra se aprueba con el pago verificado.',
                            style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.35),
                          ),
                        ),
                      if (_status != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_status!, style: const TextStyle(color: Color(0xffffd56a)))),
                      if (_error != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_error!, style: const TextStyle(color: Color(0xffff8a80)))),
                      const SizedBox(height: 14),
                      GradientButton(
                        label: window.locationRequired ? 'Verificar GPS e inscribir' : 'Inscribir escuadra',
                        leading: Icon(window.locationRequired ? CupertinoIcons.location_fill : CupertinoIcons.checkmark_seal_fill, color: Colors.white),
                        busy: _busy,
                        // Sin aceptar los términos no se puede enviar la inscripción.
                        onPressed: _terms ? _submit : null,
                      ),
                    ],
                  ),
      ),
    );
  }
}

/// Inscripción donde el capitán llena los datos de TODOS sus integrantes (igual que la web),
/// sin que cada uno necesite la app. Luego cada integrante se empadrona con el código de la
/// inscripción. Usa el endpoint POST /yo/inscripciones (misma validación que la web).
class CaptainRegisterPage extends StatefulWidget {
  const CaptainRegisterPage({super.key});

  @override
  State<CaptainRegisterPage> createState() => _CaptainRegisterPageState();
}

class _MemberForm {
  final nombres = TextEditingController();
  final apellidos = TextEditingController();
  final cedula = TextEditingController();
  final uid = TextEditingController();
  final apodo = TextEditingController();
  DateTime? birth;

  void dispose() {
    nombres.dispose();
    apellidos.dispose();
    cedula.dispose();
    uid.dispose();
    apodo.dispose();
  }
}

class _CaptainRegisterPageState extends State<CaptainRegisterPage> {
  static const _count = 4;
  RegistrationWindowInfo? _window;
  CantonOption? _canton;
  final _team = TextEditingController();
  final _phone = TextEditingController();
  final _members = List.generate(_count, (_) => _MemberForm());
  bool _terms = false;
  bool _busy = false;
  bool _loaded = false;
  String? _error;
  String? _status;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final state = RunaScope.of(context);
    _phone.text = state.account.profile?.phone ?? '';
    state.api.registrationWindow().then((window) {
      if (mounted) setState(() => _window = window);
    }).catchError((Object error) {
      if (mounted) setState(() => _error = error.toString());
    });
  }

  @override
  void dispose() {
    _team.dispose();
    _phone.dispose();
    for (final m in _members) {
      m.dispose();
    }
    super.dispose();
  }

  Future<Position> _position() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const RunaApiException('Activa el GPS de tu celular para verificar tu cantón.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw const RunaApiException('Necesitamos tu ubicación para confirmar el cantón que representas.');
    }
    return Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high, timeLimit: const Duration(seconds: 20));
  }

  Future<void> _pickBirth(int i) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _members[i].birth ?? DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1950),
      lastDate: now,
      helpText: i == 0 ? 'Tu fecha de nacimiento' : 'Nacimiento del jugador ${i + 1}',
      builder: (ctx, child) => Theme(
        data: ThemeData.dark().copyWith(colorScheme: const ColorScheme.dark(primary: RunaColors.gold, surface: Color(0xff1d1a12))),
        child: child!,
      ),
    );
    if (picked != null && mounted) setState(() => _members[i].birth = picked);
  }

  String? _validate() {
    if (_team.text.trim().length < 3) return 'Escribe el nombre de la escuadra (mínimo 3 letras).';
    if (_canton == null) return 'Elige el cantón que representa tu escuadra.';
    if (!RegExp(r'^09\d{8}$').hasMatch(_phone.text.trim())) return 'El celular del capitán debe ser 09XXXXXXXX.';
    for (var i = 0; i < _count; i++) {
      final m = _members[i];
      final who = i == 0 ? 'tú (capitán)' : 'el jugador ${i + 1}';
      if (m.nombres.text.trim().isEmpty || m.apellidos.text.trim().isEmpty) return 'Faltan nombres y apellidos de $who.';
      if (m.cedula.text.trim().length != 10) return 'La cédula de $who debe tener 10 dígitos.';
      if (m.birth == null) return 'Falta la fecha de nacimiento de $who.';
      final uid = m.uid.text.trim();
      if (uid.length < 6 || uid.length > 13) return 'El ID de Free Fire de $who tiene entre 6 y 13 números.';
      if (m.apodo.text.trim().isEmpty) return 'Falta el apodo de $who.';
    }
    if (!_terms) return 'Acepta los términos y condiciones para enviar la inscripción.';
    return null;
  }

  Future<void> _submit() async {
    final problem = _validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final canton = _canton!;
    final state = RunaScope.of(context);
    final token = state.account.session?.apiToken ?? '';
    final navigator = Navigator.of(context);
    final gps = _window?.locationRequired ?? true;
    setState(() {
      _busy = true;
      _error = null;
      _status = gps ? 'Leyendo tu GPS…' : 'Enviando la inscripción…';
    });
    String two(int n) => n.toString().padLeft(2, '0');
    String fmt(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';
    try {
      String? locationToken;
      if (gps) {
        final position = await _position();
        if (!mounted) return;
        setState(() => _status = 'Verificando tu cantón…');
        locationToken = await state.api.verifyLocation(token, cantonId: canton.id, latitude: position.latitude, longitude: position.longitude, accuracy: position.accuracy, altitude: position.altitude, speed: position.speed);
        if (!mounted) return;
      }
      setState(() => _status = 'Enviando la inscripción…');
      final members = [
        for (var i = 0; i < _count; i++)
          {
            'role': i == 0 ? 'captain' : 'starter',
            'first_names': _members[i].nombres.text.trim(),
            'last_names': _members[i].apellidos.text.trim(),
            'cedula': _members[i].cedula.text.trim(),
            'birth_date': fmt(_members[i].birth!),
            'free_fire_uid': _members[i].uid.text.trim(),
            'nickname': _members[i].apodo.text.trim(),
          },
      ];
      final registration = await state.api.submitCaptainRegistration(
        token,
        teamName: _team.text.trim(),
        cantonId: canton.id,
        locationToken: locationToken,
        phone: _phone.text.trim(),
        members: members,
      );
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      unawaited(state.refreshAccount());
      await _showDone(registration.code);
      if (mounted) navigator.pop(true);
    } on RunaApiException catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = null;
          _error = error.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = null;
          _error = 'No pudimos leer tu ubicación. Sal a un lugar abierto e inténtalo de nuevo.';
        });
      }
    }
  }

  Future<void> _showDone(String code) async {
    final link = 'https://runafire2026.com/inscripcion/$code';
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xff1d1a12),
        title: const Text('¡Escuadra inscrita! 🔥', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Código de tu inscripción: $code', style: const TextStyle(color: RunaColors.gold, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Text('Comparte este enlace con tus jugadores para que se empadronen (vinculen su cuenta) en la app:',
                style: TextStyle(color: Colors.white.withOpacity(0.85), height: 1.3)),
            const SizedBox(height: 6),
            SelectableText(link, style: const TextStyle(color: Colors.white)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: link));
              ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Enlace copiado')));
            },
            child: const Text('Copiar enlace', style: TextStyle(color: RunaColors.gold)),
          ),
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Listo', style: TextStyle(color: Colors.white))),
        ],
      ),
    );
  }

  Widget _memberCard(int i) {
    final m = _members[i];
    final birth = m.birth;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: RunaColors.gold.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(i == 0 ? 'Tú · capitán' : 'Jugador ${i + 1}',
              style: const TextStyle(color: RunaColors.gold, fontFamily: kDisplayFont, fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 8),
          TextField(controller: m.nombres, style: const TextStyle(color: Colors.white), textCapitalization: TextCapitalization.words, decoration: _darkInput('Nombres')),
          const SizedBox(height: 8),
          TextField(controller: m.apellidos, style: const TextStyle(color: Colors.white), textCapitalization: TextCapitalization.words, decoration: _darkInput('Apellidos')),
          const SizedBox(height: 8),
          TextField(controller: m.cedula, style: const TextStyle(color: Colors.white), keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)], decoration: _darkInput('Cédula', hint: '10 dígitos')),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => _pickBirth(i),
            child: InputDecorator(
              decoration: _darkInput('Fecha de nacimiento', icon: CupertinoIcons.calendar),
              child: Text(
                birth == null ? 'Tocar para elegir' : '${birth.day.toString().padLeft(2, '0')}/${birth.month.toString().padLeft(2, '0')}/${birth.year}',
                style: TextStyle(color: birth == null ? Colors.white54 : Colors.white),
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextField(controller: m.uid, style: const TextStyle(color: Colors.white), keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(13)], decoration: _darkInput('ID de Free Fire', hint: 'solo números')),
          const SizedBox(height: 8),
          TextField(controller: m.apodo, style: const TextStyle(color: Colors.white), inputFormatters: [LengthLimitingTextInputFormatter(40)], decoration: _darkInput('Apodo en el juego')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final window = _window;
    return Scaffold(
      backgroundColor: RunaColors.ink,
      appBar: AppBar(backgroundColor: RunaColors.ink, foregroundColor: Colors.white, title: const Text('Inscribir mi escuadra')),
      body: window == null
          ? Center(child: _error == null ? const CircularProgressIndicator(color: RunaColors.gold) : Padding(padding: const EdgeInsets.all(24), child: Text(_error!, style: const TextStyle(color: Color(0xffff8a80)))))
          : !window.open
              ? Padding(padding: const EdgeInsets.all(24), child: Text('Las inscripciones no están abiertas ahora.', style: TextStyle(color: Colors.white.withOpacity(0.8), height: 1.4)))
              : SafeArea(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Llena los datos de tus 4 jugadores. Tú eres el capitán. Al enviar, comparte el enlace para que cada uno se empadrone en la app.',
                            style: TextStyle(color: Colors.white.withOpacity(0.75), height: 1.35, fontSize: 13.5)),
                        const SizedBox(height: 14),
                        TextField(controller: _team, style: const TextStyle(color: Colors.white), inputFormatters: [LengthLimitingTextInputFormatter(40)], decoration: _darkInput('Nombre de la escuadra', icon: CupertinoIcons.flame)),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<CantonOption>(
                          value: _canton,
                          dropdownColor: const Color(0xff1d1a12),
                          style: const TextStyle(color: Colors.white),
                          decoration: _darkInput('Cantón que representas', icon: CupertinoIcons.location),
                          items: [for (final c in window.cantons) DropdownMenuItem(value: c, child: Text(c.name))],
                          onChanged: (value) => setState(() => _canton = value),
                        ),
                        const SizedBox(height: 10),
                        TextField(controller: _phone, style: const TextStyle(color: Colors.white), keyboardType: TextInputType.phone, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)], decoration: _darkInput('Celular del capitán', icon: CupertinoIcons.phone, hint: '09XXXXXXXX')),
                        for (var i = 0; i < _count; i++) _memberCard(i),
                        const SizedBox(height: 10),
                        CheckboxListTile(
                          value: _terms,
                          onChanged: (v) => setState(() => _terms = v ?? false),
                          activeColor: RunaColors.gold,
                          checkColor: RunaColors.ink,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text('He leído y acepto los Términos, el Reglamento y la Política de privacidad (tratamiento de datos de toda la escuadra).',
                              style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 13.5, height: 1.3)),
                        ),
                        Wrap(spacing: 4, children: [
                          for (final doc in const [
                            ('Términos', '/inscripcion/terminos-y-condiciones'),
                            ('Reglamento', '/reglamento'),
                            ('Privacidad', '/privacidad'),
                          ])
                            TextButton.icon(
                              style: TextButton.styleFrom(foregroundColor: RunaColors.gold, padding: const EdgeInsets.symmetric(horizontal: 8), visualDensity: VisualDensity.compact),
                              icon: const Icon(CupertinoIcons.doc_text, size: 16),
                              label: Text(doc.$1, style: const TextStyle(fontSize: 13, decoration: TextDecoration.underline, decorationColor: RunaColors.gold)),
                              onPressed: () => openPortalPage(doc.$2),
                            ),
                        ]),
                        if (_error != null)
                          Padding(padding: const EdgeInsets.only(top: 6), child: Text(_error!, style: const TextStyle(color: Color(0xffff8a80), fontSize: 13))),
                        if (_status != null)
                          Padding(padding: const EdgeInsets.only(top: 6), child: Text(_status!, style: const TextStyle(color: RunaColors.gold, fontSize: 13))),
                        const SizedBox(height: 12),
                        FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: RunaColors.gold, foregroundColor: RunaColors.ink, padding: const EdgeInsets.symmetric(vertical: 14)),
                          onPressed: _busy ? null : _submit,
                          child: Text(_busy ? 'Enviando…' : 'Inscribir escuadra', style: const TextStyle(fontWeight: FontWeight.w800)),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
    );
  }
}
