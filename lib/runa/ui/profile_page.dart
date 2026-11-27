import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../app_version.dart';
import '../runa_api.dart';
import '../theme.dart';
import 'app_shell.dart';
import 'login_page.dart';
import 'player_photo.dart';
import 'premium.dart';
import 'gamer_profile.dart';
import 'social_profile_page.dart';
import 'squads_page.dart';
import 'widgets.dart';


/// Opción para quien vive fuera de los cantones de la edición en curso.
const kOtherCanton = 'Otro';

/// Perfil del jugador: cuenta de Gmail, ID de Free Fire vinculado, actividad,
/// almacenamiento y cierre de sesión. Agrupado al estilo de Ajustes de iOS.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final session = state.account.session;
    final top = MediaQuery.paddingOf(context).top + kToolbarHeight;
    if (session != null && session.connected) {
      final linked = (state.account.profile?.gameId ?? '').isNotEmpty;
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: RunaColors.paper,
          body: MyGamerProfile(
            onSettings: () => pushPage(context, const AccountSettingsPage()),
            banner: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              if (!linked) InkWell(
                    key: const ValueKey('link-ff-banner'),
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => showGameProfileSheet(context),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: RunaColors.goldSoft, borderRadius: BorderRadius.circular(16), border: Border.all(color: RunaColors.gold.withOpacity(0.5))),
                      child: const Row(children: [
                        Icon(CupertinoIcons.game_controller_solid, color: RunaColors.gold),
                        SizedBox(width: 12),
                        Expanded(child: Text('Vincula tu ID de Free Fire para inscribirte, ganar XP y competir en los retos.', style: TextStyle(color: RunaColors.text, fontWeight: FontWeight.w600))),
                        Icon(CupertinoIcons.chevron_right, color: RunaColors.gold),
                      ]),
                    ),
                  ),
              if (!linked) const SizedBox(height: 12),
              const VerificationCard(),
            ]),
          ),
        ),
      );
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(kToolbarHeight),
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: RunaColors.paper.withOpacity(0.82),
                  border: Border(
                      bottom: BorderSide(
                          color: RunaColors.gold.withOpacity(0.18), width: 0.6)),
                ),
                child: AppBar(
                  backgroundColor: Colors.transparent,
                  systemOverlayStyle: SystemUiOverlayStyle.light,
                  automaticallyImplyLeading: false,
                  leading: !Navigator.of(context).canPop()
                      ? null
                      : Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Center(
                            child: GlassIconButton(
                              icon: CupertinoIcons.back,
                              tooltip: 'Volver',
                              onPressed: () => Navigator.of(context).maybePop(),
                            ),
                          ),
                        ),
                  title: const Text(
                    'Perfil',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: RunaColors.text),
                  ),
                  centerTitle: true,
                ),
              ),
            ),
          ),
        ),
        body: ListView(
          padding: EdgeInsets.fromLTRB(
              0, top + 8, 0, MediaQuery.paddingOf(context).bottom + 32),
          children: [
            PageBody(
              child: session == null
                  ? const _SignedOutProfile()
                  : _SignedInProfile(session: session),
            ),
          ],
        ),
      ),
    );
  }
}

// ===========================================================================
// Con sesión
// ===========================================================================

class _SignedInProfile extends StatelessWidget {
  const _SignedInProfile({required this.session});

  final AccountSession session;

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final profile = state.account.profile;
    final registration = state.primaryRegistration;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(session: session, profile: profile),
        const SizedBox(height: 22),
        _GameCard(session: session, profile: profile),
        const SizedBox(height: 16),
        Row(
          children: [
            _StatTile(
                value: '${state.registrations.length}', label: 'Inscripciones'),
            const SizedBox(width: 10),
            _StatTile(value: '${state.favoriteCount}', label: 'Favoritos'),
            const SizedBox(width: 10),
            _StatTile(value: '${state.reminderCount}', label: 'Recordatorios'),
          ],
        ),
        _Group(
          title: 'Mi actividad',
          children: [
            _Row(
              icon: CupertinoIcons.person_3_fill,
              tint: RunaColors.gold,
              title: 'Mi inscripción',
              detail: registration == null
                  ? 'Sin inscripción'
                  : registration.stage.label,
              onTap: () => ShellScope.go(context, RunaTab.registration),
            ),
            if (session.connected) ...[
              _Row(
                key: const ValueKey('my-squads'),
                icon: CupertinoIcons.person_3_fill,
                tint: const Color(0xffff762e),
                title: 'Mis escuadras',
                detail: 'Crear e invitar',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SquadsPage())),
              ),
              _Row(
                key: const ValueKey('player-photo'),
                icon: CupertinoIcons.camera_fill,
                tint: state.hasPlayerPhoto ? RunaColors.ok : RunaColors.danger,
                title: 'Mi foto de jugador',
                detail: state.hasPlayerPhoto ? 'Lista' : 'Obligatoria',
                onTap: () => pickAndUploadPlayerPhoto(context),
              ),
              _Row(
                key: const ValueKey('personal-data'),
                icon: CupertinoIcons.doc_text_fill,
                tint: RunaColors.gold,
                title: 'Mis datos para inscribir',
                detail: state.missingRegistrationData.where((m) => m != 'foto').isEmpty ? 'Completos' : 'Faltan datos',
                onTap: () => showPersonalDataSheet(context),
              ),
            ],
            if (session.connected)
              _Row(
                key: const ValueKey('link-captain'),
                icon: CupertinoIcons.link_circle_fill,
                tint: RunaColors.info,
                title: 'Vincular mis escuadras',
                detail: 'Como capitán',
                onTap: () => showLinkCaptainSheet(context),
              ),
            _Row(
              icon: CupertinoIcons.bell_fill,
              tint: RunaColors.danger,
              title: 'Notificaciones',
              badge: state.unreadNotices,
              onTap: () => openNotifications(context),
            ),
            _Row(
              icon: CupertinoIcons.heart_fill,
              tint: const Color(0xffff4f7a),
              title: 'Favoritos',
              detail: '${state.favoriteCount}',
              onTap: () => ShellScope.go(context, RunaTab.events),
            ),
          ],
        ),
        _Group(
          title: 'Datos y almacenamiento',
          footer:
              'El contenido se guarda en el teléfono y se actualiza como máximo cada '
              '${AppState.freshFor.inMinutes} minutos para no sobrecargar el servidor.',
          children: [
            _Row(
              icon: CupertinoIcons.arrow_clockwise,
              tint: RunaColors.info,
              title: 'Actualizar contenido',
              detail: _ago(state.updatedAt),
              onTap: () async {
                await state.refresh(force: true);
                if (context.mounted)
                  showRunaSnack(context, 'Contenido actualizado');
              },
            ),
            SwitchListTile.adaptive(
              key: const ValueKey('reduce-motion'),
              secondary: const Icon(CupertinoIcons.wand_stars, color: RunaColors.info),
              title: const Text('Reducir animaciones'),
              subtitle: const Text('Menos movimiento y transiciones más simples'),
              value: state.reduceMotion,
              onChanged: state.setReduceMotion,
            ),
            _Row(
              icon: CupertinoIcons.photo_on_rectangle,
              tint: RunaColors.ok,
              title: 'Liberar memoria de imágenes',
              onTap: () {
                PaintingBinding.instance.imageCache
                  ..clear()
                  ..clearLiveImages();
                showRunaSnack(context, 'Memoria de imágenes liberada');
              },
            ),
          ],
        ),
        const _HelpGroup(),
        _Group(
          footer:
              'Al cerrar sesión se conservan tus inscripciones guardadas y tu ID de juego '
              'para la próxima vez que ingreses con la misma cuenta.',
          children: [
            _Row(
              key: const ValueKey('profile-sign-out'),
              icon: CupertinoIcons.square_arrow_right,
              tint: RunaColors.danger,
              title: 'Cerrar sesión',
              destructive: true,
              chevron: false,
              onTap: () => _confirmSignOut(context, state),
            ),
            _Row(
              icon: CupertinoIcons.trash,
              tint: RunaColors.danger,
              title: 'Borrar mis datos del teléfono',
              destructive: true,
              chevron: false,
              onTap: () => _confirmDelete(context, state),
            ),
          ],
        ),
        if (session.connected)
          _Group(
            title: 'Privacidad y seguridad',
            footer: 'Eliminar tu cuenta borra tu perfil, fotos, amigos y mensajes. Las inscripciones ya enviadas a un torneo se conservan como registro oficial del campeonato.',
            children: [
              _Row(
                key: const ValueKey('blocked-players'),
                icon: CupertinoIcons.hand_raised_fill,
                tint: RunaColors.info,
                title: 'Jugadores bloqueados',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BlockedPlayersPage())),
              ),
              _Row(
                key: const ValueKey('delete-account'),
                icon: CupertinoIcons.delete_solid,
                tint: RunaColors.danger,
                title: 'Eliminar mi cuenta',
                destructive: true,
                chevron: false,
                onTap: () => confirmDeleteAccount(context),
              ),
            ],
          ),
        const _VersionFooter(),
      ],
    );
  }

  Future<void> _confirmSignOut(BuildContext context, AppState state) async {
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('¿Cerrar sesión?'),
        content: Text('Saldrás de ${session.google ? session.email : session.displayName}.'),
        actions: [
          CupertinoDialogAction(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    HapticFeedback.mediumImpact();
    Navigator.of(context).popUntil((route) => route.isFirst);
    await state.signOut();
  }

  Future<void> _confirmDelete(BuildContext context, AppState state) async {
    final ok = await showCupertinoDialog<bool>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('¿Borrar tus datos?'),
        content: const Text(
          'Se eliminarán del teléfono tu ID de juego, las inscripciones guardadas sin enviar, '
          'el chat con soporte y los avisos leídos. No se puede deshacer.',
        ),
        actions: [
          CupertinoDialogAction(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    HapticFeedback.heavyImpact();
    Navigator.of(context).popUntil((route) => route.isFirst);
    await state.deleteLocalAccount();
  }
}

String _ago(DateTime? at) {
  if (at == null) return '';
  final diff = DateTime.now().difference(at);
  if (diff.inMinutes < 1) return 'Ahora';
  if (diff.inMinutes < 60) return 'Hace ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'Hace ${diff.inHours} h';
  return 'Hace ${diff.inDays} d';
}

const _months = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic'
];

/// Cambiar el nombre que vino de Gmail: se guarda en el teléfono y en el servidor (es el que ven los demás jugadores
/// en comentarios, chats, escuadras y menciones).
Future<void> editDisplayName(BuildContext context) async {
  final state = RunaScope.of(context);
  final session = state.account.session;
  if (session == null) return;
  final controller = TextEditingController(text: session.displayName);
  final name = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Tu nombre en RUNA FIRE'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(
          key: const ValueKey('display-name-input'),
          controller: controller,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Nombre o apodo'),
        ),
        const Text('Así te verán en comentarios, chats y menciones (@). Tu correo de Gmail no cambia.', style: TextStyle(color: RunaColors.muted, fontSize: 12.5)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(key: const ValueKey('display-name-save'), onPressed: () => Navigator.pop(context, controller.text), child: const Text('Guardar')),
      ],
    ),
  );
  controller.dispose();
  final clean = (name ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
  if (name == null || !context.mounted || clean == session.displayName) return;
  if (clean.length < 2) {
    showRunaSnack(context, 'Escribe al menos 2 letras.', error: true);
    return;
  }
  try {
    await state.api.updateNickname(session.apiToken, clean);
    await state.account.renameDisplay(clean);
    if (context.mounted) showRunaSnack(context, 'Listo, ahora eres $clean.');
    state.syncNow();
  } on RunaApiException catch (error) {
    if (context.mounted) showRunaSnack(context, error.message, error: true);
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.session, required this.profile});

  final AccountSession session;
  final PlayerProfile? profile;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RunaColors.goldGradient,
            boxShadow: [
              BoxShadow(
                  color: RunaColors.gold.withOpacity(0.35),
                  blurRadius: 30,
                  offset: const Offset(0, 12))
            ],
          ),
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
                shape: BoxShape.circle, color: RunaColors.paper),
            child: Builder(builder: (context) {
              final state = RunaScope.of(context);
              final avatar = state.playerPhoto != null
                  ? PlayerPhotoAvatar(size: 92, fallback: session.initials)
                  : UserAvatar(session: session, size: 92);
              if (!session.connected) return avatar;
              // Tocar la foto la cambia: es la que usa la organización para identificar al jugador.
              return GestureDetector(
                key: const ValueKey('profile-photo'),
                onTap: () => pickAndUploadPlayerPhoto(context),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    avatar,
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: state.hasPlayerPhoto ? RunaColors.ink : RunaColors.danger,
                          border: Border.all(color: RunaColors.paper, width: 2),
                        ),
                        child: const Icon(CupertinoIcons.camera_fill, size: 14, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: 14),
        InkWell(
          key: const ValueKey('edit-display-name'),
          borderRadius: BorderRadius.circular(12),
          onTap: session.connected ? () => editDisplayName(context) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                child: Text(
                  session.displayName,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: RunaColors.text),
                ),
              ),
              if (session.connected) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(CupertinoIcons.pencil, size: 18, color: RunaColors.goldText)),
            ]),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          session.google ? session.email : 'Código ${session.code}',
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14.5, color: RunaColors.muted),
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            const _Pill(
              icon: CupertinoIcons.checkmark_seal_fill,
              label: 'Cuenta de Google · sincronizada',
              color: RunaColors.ok,
            ),
            if (profile?.canton.isNotEmpty ?? false)
              _Pill(
                  icon: CupertinoIcons.location_solid,
                  label: profile!.canton,
                  color: RunaColors.goldText),
          ],
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withOpacity(0.22), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12.5, fontWeight: FontWeight.w600, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta oscura con el ID de Free Fire, como un carné de jugador.
class _GameCard extends StatelessWidget {
  const _GameCard({required this.session, required this.profile});

  final AccountSession session;
  final PlayerProfile? profile;

  @override
  Widget build(BuildContext context) {
    final linked = profile?.linked ?? false;
    const label = TextStyle(
      fontFamily: kDisplayFont,
      fontWeight: FontWeight.w700,
      fontSize: 12,
      letterSpacing: 0.6,
      color: RunaColors.gold,
    );
    return Container(
      key: const ValueKey('game-card'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff3a2f14), Color(0xff15110a), RunaColors.ink],
        ),
        border: Border.all(color: RunaColors.gold.withOpacity(0.3), width: 0.8),
        boxShadow: [
          BoxShadow(
              color: RunaColors.gold.withOpacity(0.22),
              blurRadius: 30,
              offset: const Offset(0, 14))
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: [
            Positioned(
              right: -30,
              bottom: -30,
              child: Opacity(
                  opacity: 0.1,
                  child: Image.asset(kRunaEmblemLarge,
                      width: 170, cacheWidth: 340)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(CupertinoIcons.game_controller_solid,
                          size: 18, color: RunaColors.gold),
                      const SizedBox(width: 8),
                      const Expanded(
                          child: Text('FREE FIRE · ID DE JUGADOR',
                              style: label, overflow: TextOverflow.ellipsis)),
                      _Pill(
                        icon: linked
                            ? CupertinoIcons.link
                            : CupertinoIcons.exclamationmark_circle,
                        label: linked ? 'Vinculado' : 'Sin vincular',
                        color:
                            linked ? const Color(0xff4cd17a) : RunaColors.gold2,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (linked) ...[
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        profile!.formattedId,
                        style: const TextStyle(
                          fontFamily: kDisplayFont,
                          fontWeight: FontWeight.w700,
                          fontSize: 38,
                          height: 1,
                          letterSpacing: -0.8,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        if (profile!.nickname.isNotEmpty) profile!.nickname,
                        if (profile!.linkedAt != null)
                          'desde ${profile!.linkedAt!.day} ${_months[profile!.linkedAt!.month - 1]} ${profile!.linkedAt!.year}',
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14, color: RunaColors.onInk),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Vinculado a ${session.google ? session.email : session.displayName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12, color: RunaColors.onInkMuted),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _DarkButton(
                            icon: CupertinoIcons.doc_on_doc,
                            label: 'Copiar ID',
                            onTap: () {
                              Clipboard.setData(
                                  ClipboardData(text: profile!.gameId));
                              HapticFeedback.selectionClick();
                              showRunaSnack(context, 'ID copiado');
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _DarkButton(
                            icon: CupertinoIcons.pencil,
                            label: 'Editar',
                            onTap: () => showGameProfileSheet(context),
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    const Text(
                      'Vincula tu ID de Free Fire',
                      style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                          color: Colors.white),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Tus inscripciones se completan solas y la organización puede verificar tu cuenta '
                      'antes de entregar las claves de sala.',
                      style: TextStyle(
                          fontSize: 13.5,
                          height: 1.4,
                          color: RunaColors.onInkMuted),
                    ),
                    const SizedBox(height: 16),
                    GradientButton(
                      key: const ValueKey('link-game-id'),
                      label: 'Vincular ID de juego',
                      leading: const Icon(CupertinoIcons.link,
                          color: Colors.white, size: 20),
                      onPressed: () => showGameProfileSheet(context),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DarkButton extends StatelessWidget {
  const _DarkButton(
      {required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withOpacity(0.16), width: 0.8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: RunaColors.gold),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Glass(
        radius: 20,
        opacity: 0.7,
        blur: 18,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontFamily: kDisplayFont,
                fontWeight: FontWeight.w700,
                fontSize: 26,
                height: 1,
                color: RunaColors.text,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: RunaColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

// ===========================================================================
// Sin sesión
// ===========================================================================

class _SignedOutProfile extends StatelessWidget {
  const _SignedOutProfile();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        const Center(child: UserAvatar(session: null, size: 96)),
        const SizedBox(height: 16),
        const Text(
          'Tu perfil Runa Fire',
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: RunaColors.text),
        ),
        const SizedBox(height: 6),
        const Text(
          'Ingresa con Gmail para vincular tu ID de Free Fire, seguir tus inscripciones y recibir las claves de sala.',
          textAlign: TextAlign.center,
          style:
              TextStyle(fontSize: 14.5, height: 1.45, color: RunaColors.muted),
        ),
        const SizedBox(height: 22),
        GradientButton(
          label: 'Ingresar',
          leading: const GoogleGlyph(size: 28),
          onPressed: () => pushPage(context, const LoginPage()),
        ),
        const _HelpGroup(),
        const _VersionFooter(),
      ],
    );
  }
}

// ===========================================================================
// Grupos al estilo Ajustes de iOS
// ===========================================================================

class _HelpGroup extends StatelessWidget {
  const _HelpGroup();

  @override
  Widget build(BuildContext context) {
    return _Group(
      title: 'Ayuda',
      children: [
        _Row(
          icon: CupertinoIcons.chat_bubble_2_fill,
          tint: RunaColors.ok,
          title: 'Soporte',
          detail: 'Escríbenos',
          onTap: () => openSupport(context),
        ),
        _Row(
          icon: CupertinoIcons.info_circle_fill,
          tint: RunaColors.ink,
          title: 'Acerca de Runa Fire',
          onTap: () => _showAbout(context),
        ),
      ],
    );
  }

  void _showAbout(BuildContext context) {
    final brand = RunaScope.of(context).content?.brand;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: false,
      backgroundColor: Colors.transparent,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Glass(
          radius: 28,
          opacity: 0.86,
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(kRunaEmblemLarge, width: 84, cacheWidth: 250),
                const SizedBox(height: 10),
                const Text('RUNA FIRE',
                    style: TextStyle(
                        fontFamily: kHeroFont,
                        fontSize: 28,
                        color: RunaColors.gold)),
                const SizedBox(height: 4),
                Text(
                  brand?.tagline.isNotEmpty == true
                      ? brand!.tagline
                      : 'Organizadores de eventos e-sport',
                  textAlign: TextAlign.center,
                  style:
                      const TextStyle(fontSize: 14.5, color: RunaColors.muted),
                ),
                if (brand?.origin.isNotEmpty == true) ...[
                  const SizedBox(height: 10),
                  Text(
                    brand!.origin,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 13.5, height: 1.45, color: RunaColors.text),
                  ),
                ],
                const SizedBox(height: 16),
                const Text('Versión $kAppVersion',
                    style: TextStyle(fontSize: 12, color: RunaColors.faint)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VersionFooter extends StatelessWidget {
  const _VersionFooter();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 26),
      child: Text(
        'Runa Fire $kAppVersion · Hecho en la Amazonía',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: RunaColors.faint),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({this.title, required this.children, this.footer});

  final String? title;
  final List<Widget> children;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(left: 16, bottom: 8),
              child: Text(
                title!.toUpperCase(),
                style: const TextStyle(
                    fontSize: 12.5,
                    letterSpacing: 0.4,
                    color: RunaColors.muted),
              ),
            ),
          Glass(
            radius: 22,
            opacity: 0.74,
            blur: 20,
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    Padding(
                      padding: const EdgeInsets.only(left: 62),
                      child: Divider(
                          height: 0.6,
                          thickness: 0.6,
                          color: RunaColors.line),
                    ),
                  children[i],
                ],
              ],
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(footer!,
                  style: const TextStyle(
                      fontSize: 12.5, height: 1.4, color: RunaColors.faint)),
            ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.icon,
    required this.tint,
    required this.title,
    required this.onTap,
    this.detail = '',
    this.badge = 0,
    this.destructive = false,
    this.chevron = true,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String detail;
  final int badge;
  final bool destructive;
  final bool chevron;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(9),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color.lerp(tint, Colors.white, 0.18)!, tint],
                    ),
                  ),
                  child: Icon(icon,
                      size: 18,
                      color: tint == RunaColors.ink
                          ? RunaColors.gold
                          : Colors.white),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 3,
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight:
                          destructive ? FontWeight.w600 : FontWeight.w500,
                      color: destructive ? RunaColors.danger : RunaColors.text,
                    ),
                  ),
                ),
                if (badge > 0)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                        color: RunaColors.danger,
                        borderRadius: BorderRadius.circular(20)),
                    child: Text('$badge',
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white)),
                  )
                else if (detail.isNotEmpty)
                  Expanded(
                    flex: 2,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                            fontSize: 14.5, color: RunaColors.faint),
                      ),
                    ),
                  ),
                if (chevron) ...[
                  const SizedBox(width: 6),
                  Icon(CupertinoIcons.chevron_forward,
                      size: 16, color: RunaColors.faint),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
// Hoja para vincular / editar el ID de juego
// ===========================================================================

Future<void> showGameProfileSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: false,
    backgroundColor: Colors.transparent,
    builder: (_) => const _GameProfileSheet(),
  );
}

class _GameProfileSheet extends StatefulWidget {
  const _GameProfileSheet();

  @override
  State<_GameProfileSheet> createState() => _GameProfileSheetState();
}

class _GameProfileSheetState extends State<_GameProfileSheet> {
  final _form = GlobalKey<FormState>();
  final _id = TextEditingController();
  final _nick = TextEditingController();
  final _phone = TextEditingController();
  String? _canton;
  bool _loaded = false;

  /// Cantones de la edición en curso (los manda el servidor: Orellana, Napo…).
  List<String> _cantons = const [kOtherCanton];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final state = RunaScope.of(context);
    final profile = state.account.profile;
    if (profile != null) {
      _id.text = profile.gameId;
      _nick.text = profile.nickname;
      _phone.text = profile.phone;
      if (profile.canton.isNotEmpty) {
        _canton = profile.canton;
        _cantons = [profile.canton, if (profile.canton != kOtherCanton) kOtherCanton];
      }
    }
    state.api.registrationWindow().then((window) {
      if (!mounted || window.cantons.isEmpty) return;
      setState(() {
        _cantons = [for (final c in window.cantons) c.name, kOtherCanton];
        // Un cantón de otra edición (p. ej. Tena en la edición de Orellana) ya no aplica.
        if (_canton != null && !_cantons.contains(_canton)) _canton = null;
      });
    }).catchError((Object _) {});
  }

  @override
  void dispose() {
    _id.dispose();
    _nick.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) {
      HapticFeedback.heavyImpact();
      return;
    }
    final state = RunaScope.of(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final error = await state.saveProfile(
      PlayerProfile(
          gameId: _id.text,
          nickname: _nick.text,
          canton: _canton ?? '',
          phone: _phone.text),
    );
    HapticFeedback.mediumImpact();
    navigator.pop();
    messenger.showSnackBar(SnackBar(
      content: Text(error == null
          ? 'ID de Free Fire vinculado'
          : 'Guardado en el teléfono. El servidor dijo: $error'),
    ));
  }

  Future<void> _unlink() async {
    final state = RunaScope.of(context);
    final navigator = Navigator.of(context);
    await state.account.unlinkGame();
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final linked = RunaScope.of(context).account.profile?.linked ?? false;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: Glass(
          radius: 30,
          opacity: 0.92,
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Form(
                key: _form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 5,
                        decoration: BoxDecoration(
                          color: RunaColors.lineStrong,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      linked
                          ? 'Editar datos de jugador'
                          : 'Vincular ID de Free Fire',
                      style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                          color: RunaColors.text),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'En Free Fire toca tu avatar (arriba a la izquierda): el ID aparece debajo de tu nombre.',
                      style: TextStyle(
                          fontSize: 13.5, height: 1.4, color: RunaColors.muted),
                    ),
                    const SizedBox(height: 18),
                    TextFormField(
                      key: const ValueKey('game-id-field'),
                      controller: _id,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(12)
                      ],
                      decoration: const InputDecoration(
                        labelText: 'ID de jugador',
                        hintText: 'Ej. 123456789',
                        prefixIcon: Icon(CupertinoIcons.game_controller),
                      ),
                      validator: (v) {
                        final value = (v ?? '').trim();
                        if (value.isEmpty) return 'Escribe tu ID de Free Fire';
                        if (value.length < 8)
                          return 'El ID tiene entre 8 y 12 dígitos';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const ValueKey('game-nick-field'),
                      controller: _nick,
                      textInputAction: TextInputAction.next,
                      inputFormatters: [LengthLimitingTextInputFormatter(24)],
                      decoration: const InputDecoration(
                        labelText: 'Apodo en el juego',
                        prefixIcon: Icon(CupertinoIcons.person),
                      ),
                      validator: (v) =>
                          (v ?? '').trim().isEmpty ? 'Escribe tu apodo' : null,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _canton,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Cantón',
                        prefixIcon: Icon(CupertinoIcons.location),
                      ),
                      items: [
                        for (final c in _cantons)
                          DropdownMenuItem(value: c, child: Text(c))
                      ],
                      onChanged: (v) => setState(() => _canton = v),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10)
                      ],
                      decoration: const InputDecoration(
                        labelText: 'WhatsApp (opcional)',
                        hintText: '09XXXXXXXX',
                        prefixIcon: Icon(CupertinoIcons.phone),
                      ),
                      validator: (v) {
                        final value = (v ?? '').trim();
                        if (value.isNotEmpty && value.length != 10)
                          return 'Debe tener 10 dígitos';
                        return null;
                      },
                    ),
                    const SizedBox(height: 20),
                    GradientButton(
                      key: const ValueKey('save-game-id'),
                      label: linked ? 'Guardar cambios' : 'Vincular',
                      onPressed: _save,
                    ),
                    if (linked)
                      TextButton(
                        onPressed: _unlink,
                        style: TextButton.styleFrom(
                          foregroundColor: RunaColors.danger,
                          minimumSize: const Size.fromHeight(46),
                        ),
                        child: const Text('Desvincular ID'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
// Hoja para vincular las escuadras donde el jugador es capitán
// ===========================================================================

Future<void> showLinkCaptainSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: false,
    backgroundColor: Colors.transparent,
    builder: (_) => const _LinkCaptainSheet(),
  );
}

class _LinkCaptainSheet extends StatefulWidget {
  const _LinkCaptainSheet();

  @override
  State<_LinkCaptainSheet> createState() => _LinkCaptainSheetState();
}

class _LinkCaptainSheetState extends State<_LinkCaptainSheet> {
  final _form = GlobalKey<FormState>();
  final _id = TextEditingController();
  final _cedula = TextEditingController();
  bool _busy = false;
  String? _error;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _id.text = RunaScope.of(context).account.profile?.gameId ?? '';
  }

  @override
  void dispose() {
    _id.dispose();
    _cedula.dispose();
    super.dispose();
  }

  Future<void> _link() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final state = RunaScope.of(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final count = await state.linkCaptain(
          gameId: _id.text.trim(), cedula: _cedula.text.trim());
      HapticFeedback.mediumImpact();
      navigator.pop();
      messenger.showSnackBar(SnackBar(
          content: Text(count == 1
              ? 'Escuadra vinculada a tu cuenta'
              : '$count escuadras vinculadas a tu cuenta')));
    } on RunaApiException catch (error) {
      HapticFeedback.heavyImpact();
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
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: Glass(
          radius: 30,
          opacity: 0.92,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: SafeArea(
            top: false,
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Vincular mis escuadras',
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: RunaColors.text),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Usa tu ID de Free Fire de capitán y tu cédula como contraseña. La cédula no se guarda en la app.',
                    style: TextStyle(
                        fontSize: 13.5, height: 1.4, color: RunaColors.muted),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _id,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(20)
                    ],
                    decoration: const InputDecoration(
                        labelText: 'ID de Free Fire del capitán',
                        prefixIcon: Icon(CupertinoIcons.game_controller)),
                    validator: (v) => (v ?? '').trim().length < 5
                        ? 'Escribe tu ID de Free Fire'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _cedula,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10)
                    ],
                    decoration: const InputDecoration(
                        labelText: 'Cédula (10 números)',
                        prefixIcon: Icon(CupertinoIcons.lock)),
                    validator: (v) => (v ?? '').trim().length != 10
                        ? 'La cédula tiene 10 números'
                        : null,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!,
                        style: const TextStyle(
                            fontSize: 13, color: RunaColors.danger)),
                  ],
                  const SizedBox(height: 18),
                  GradientButton(
                      label: 'Vincular', busy: _busy, onPressed: _link),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Elimina la cuenta de la app (requisito de Google Play): hay que escribir ELIMINAR para confirmar.
Future<void> confirmDeleteAccount(BuildContext context) async {
  final controller = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Eliminar mi cuenta'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Se borran tu perfil, fotos, amigos, mensajes y escuadras en formación. No se puede deshacer.'),
        const SizedBox(height: 12),
        TextField(controller: controller, decoration: const InputDecoration(labelText: 'Escribe ELIMINAR para confirmar')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: RunaColors.danger),
          onPressed: () => Navigator.pop(context, controller.text.trim().toUpperCase() == 'ELIMINAR'),
          child: const Text('Eliminar'),
        ),
      ],
    ),
  );
  controller.dispose();
  if (ok != true || !context.mounted) return;
  final state = RunaScope.of(context);
  try {
    await state.api.deleteAccount(state.account.session?.apiToken ?? '');
    await state.signOut();
    if (context.mounted) showRunaSnack(context, 'Tu cuenta fue eliminada.');
  } on RunaApiException catch (error) {
    if (context.mounted) showRunaSnack(context, error.message, error: true);
  }
}

/// Jugadores que bloqueé (puedo desbloquearlos).
class BlockedPlayersPage extends StatefulWidget {
  const BlockedPlayersPage({super.key});

  @override
  State<BlockedPlayersPage> createState() => _BlockedPlayersPageState();
}

class _BlockedPlayersPageState extends State<BlockedPlayersPage> {
  List<BlockedPlayer>? _items;
  bool _started = false;

  String get _token => RunaScope.of(context).account.session?.apiToken ?? '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await RunaScope.of(context).api.blockedPlayers(_token);
      if (mounted) setState(() => _items = items);
    } on RunaApiException catch (error) {
      if (mounted) {
        setState(() => _items = const []);
        showRunaSnack(context, error.message, error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(title: const Text('BLOQUEADOS')),
      body: items == null
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
              ? const Center(child: Text('No has bloqueado a nadie.'))
              : ListView(children: [
                  for (final p in items)
                    ListTile(
                      leading: CircleAvatar(backgroundImage: p.photo != null ? CachedNetworkImageProvider(p.photo!) : null, child: p.photo == null ? Text(p.nickname.isEmpty ? '?' : p.nickname[0]) : null),
                      title: Text(p.nickname),
                      trailing: TextButton(
                        onPressed: () async {
                          await RunaScope.of(context).api.unblockPlayer(_token, p.id);
                          await _load();
                        },
                        child: const Text('Desbloquear'),
                      ),
                    ),
                ]),
    );
  }
}

/// Ajustes de la cuenta: ID de Free Fire, inscripción, escuadras, datos, notificaciones, almacenamiento, ayuda,
/// privacidad y sesión (lo que antes estaba debajo del perfil).
class AccountSettingsPage extends StatelessWidget {
  const AccountSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = RunaScope.of(context).account.session;
    return Scaffold(
      appBar: AppBar(title: const Text('AJUSTES')),
      body: ListView(padding: EdgeInsets.fromLTRB(0, 8, 0, MediaQuery.paddingOf(context).bottom + 32), children: [
        PageBody(child: session == null ? const _SignedOutProfile() : _SignedInProfile(session: session)),
      ]),
    );
  }
}

/// Verificación de la cuenta: checklist (ID de Free Fire, foto, datos y una red social vinculada).
/// Con todo completo, la organización revisa la cuenta y da la insignia dorada de verificada.
class VerificationCard extends StatefulWidget {
  const VerificationCard({super.key});

  @override
  State<VerificationCard> createState() => _VerificationCardState();
}

class _VerificationCardState extends State<VerificationCard> {
  String _tiktok = '';
  String _instagram = '';
  bool _verified = false;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _load();
    }
  }

  Future<void> _load() async {
    final state = RunaScope.of(context);
    final token = state.account.session?.apiToken ?? '';
    if (token.isEmpty) return;
    try {
      final mine = await state.api.mySocialProfile(token);
      if (!mounted) return;
      setState(() {
        _tiktok = mine.profile.tiktok ?? '';
        _instagram = mine.profile.instagram ?? '';
        _verified = mine.profile.accountVerified;
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final linkedGame = (state.account.profile?.gameId ?? '').isNotEmpty;
    final photo = state.hasPlayerPhoto;
    final data = state.missingRegistrationData.where((m) => m != 'foto').isEmpty;
    final social = _tiktok.isNotEmpty || _instagram.isNotEmpty;
    final steps = [
      (linkedGame, 'ID de Free Fire', () => showGameProfileSheet(context)),
      (photo, 'Foto de jugador', () => pickAndUploadPlayerPhoto(context)),
      (data, 'Datos personales', () => showPersonalDataSheet(context)),
      (social, social ? 'Red social: ${_instagram.isNotEmpty ? '@$_instagram' : '@$_tiktok'}' : 'Instagram o TikTok', () async {
        await pushPage(context, const MySocialProfilePage());
        if (mounted) _load();
      }),
    ];
    final done = steps.where((s) => s.$1).length;
    final complete = done == steps.length;
    final (title, subtitle, color) = _verified
        ? ('Cuenta verificada', 'Tienes la insignia dorada: la organización confirmó tus datos y tus redes.', RunaColors.ok)
        : complete
            ? ('Verificación en revisión', 'Todo listo: la organización revisa tus datos y tus redes para darte la insignia dorada.', RunaColors.gold)
            : ('Verifica tu cuenta  $done/${steps.length}', 'Completa estos pasos y vincula tu Instagram o TikTok para obtener la insignia dorada.', RunaColors.gold);
    return Container(
      key: const ValueKey('verification-card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: RunaColors.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: color.withOpacity(0.5))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(_verified ? CupertinoIcons.checkmark_seal_fill : CupertinoIcons.checkmark_shield_fill, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: const TextStyle(color: RunaColors.text, fontWeight: FontWeight.w700, fontSize: 15.5))),
        ]),
        const SizedBox(height: 6),
        Text(subtitle, style: const TextStyle(color: RunaColors.muted, fontSize: 13, height: 1.35)),
        if (!_verified) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: done / steps.length, minHeight: 6, color: color, backgroundColor: RunaColors.gold.withOpacity(0.15)),
          ),
          const SizedBox(height: 6),
          for (final (ok, label, action) in steps)
            InkWell(
              onTap: action,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(children: [
                  Icon(ok ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle, size: 20, color: ok ? RunaColors.ok : RunaColors.muted),
                  const SizedBox(width: 10),
                  Expanded(child: Text(label, style: TextStyle(color: RunaColors.text, fontSize: 14, decoration: ok ? TextDecoration.none : null))),
                  if (!ok) const Icon(CupertinoIcons.chevron_right, size: 16, color: RunaColors.gold),
                ]),
              ),
            ),
        ],
      ]),
    );
  }
}
