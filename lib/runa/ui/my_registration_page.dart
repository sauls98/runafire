import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import 'app_shell.dart';
import 'cards.dart';
import 'login_page.dart';
import 'profile_page.dart';
import 'widgets.dart';

/// Estado de las inscripciones: validación, aceptación, progreso, claves de
/// sala y cronograma de cada integrante.
class MyRegistrationPage extends StatefulWidget {
  const MyRegistrationPage({super.key});

  @override
  State<MyRegistrationPage> createState() => _MyRegistrationPageState();
}

class _MyRegistrationPageState extends State<MyRegistrationPage> {
  String? _selectedCode;

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final registrations = state.registrations;
    Registration? selected;
    if (registrations.isNotEmpty) {
      selected = registrations.firstWhere(
        (r) => r.code == _selectedCode,
        orElse: () => state.primaryRegistration ?? registrations.first,
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: RunaTopBar(
        title: 'Mi inscripción',
        onNotifications: () => openNotifications(context),
        onSupport: () => openSupport(context),
      ),
      body: RefreshIndicator(
        color: RunaColors.ink,
        backgroundColor: RunaColors.gold,
        onRefresh: () => state.refresh(force: true),
        edgeOffset: MediaQuery.paddingOf(context).top,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const TopInset(),
            if (selected == null)
              _SignedOut(signedIn: state.signedIn)
            else ...[
              if (registrations.length > 1)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: ChipFilters(
                    labels: [for (final r in registrations) r.team],
                    index: registrations.indexOf(selected),
                    onChanged: (i) => setState(() => _selectedCode = registrations[i].code),
                  ),
                ),
              PageBody(child: _RegistrationView(registration: selected)),
            ],
            if (state.signedIn)
              PageBody(
                padding: const EdgeInsets.fromLTRB(18, 24, 18, 0),
                child: Center(
                  child: TextButton.icon(
                    onPressed: () => pushPage(context, const ProfilePage()),
                    icon: const Icon(CupertinoIcons.person_crop_circle, size: 18),
                    label: const Text('MI PERFIL Y CUENTA'),
                  ),
                ),
              ),
            const BottomInset(extra: 30),
          ],
        ),
      ),
    );
  }
}

class _SignedOut extends StatelessWidget {
  const _SignedOut({required this.signedIn});

  final bool signedIn;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const PageHero(
          kicker: 'Tu escuadra',
          title: 'Mi inscripción',
          subtitle: 'Sigue la validación, recibe las claves de sala y el cronograma de cada integrante.',
        ),
        PageBody(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
          child: Column(
            children: [
              EmptyState(
                icon: CupertinoIcons.person_crop_rectangle,
                title: signedIn ? 'Sin inscripciones' : 'Ingresa a tu cuenta',
                message: signedIn
                    ? 'Aún no tienes inscripciones. Elige un evento con inscripción abierta.'
                    : 'Usa el código de inscripción de tu escuadra para ver su estado.',
                actionLabel: signedIn ? 'Ver eventos' : 'Ingresar',
                onAction: signedIn
                    ? () => ShellScope.go(context, RunaTab.events)
                    : () => pushPage(context, const LoginPage()),
              ),
              const SizedBox(height: 22),
              const SectionTitle(title: 'Cómo', accent: 'funciona'),
              Panel(
                accent: false,
                child: Column(
                  children: [
                    for (var i = 0; i < RegistrationStage.values.length; i++)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: RunaColors.ink,
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w700, color: RunaColors.gold),
                          ),
                        ),
                        title: Text(RegistrationStage.values[i].label.toUpperCase(), style: Theme.of(context).textTheme.titleSmall),
                        subtitle: Text(RegistrationStage.values[i].hint, style: const TextStyle(fontSize: 13)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RegistrationView extends StatelessWidget {
  const _RegistrationView({required this.registration});

  final Registration registration;

  @override
  Widget build(BuildContext context) {
    final r = registration;
    final state = RunaScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        _Header(registration: r),
        if (r.observation.isNotEmpty) ...[
          const SizedBox(height: 12),
          NoticeBox(
            icon: CupertinoIcons.exclamationmark_octagon,
            tone: TagTone.danger,
            title: 'Observación del organizador',
            message: r.observation,
            onTap: () => openSupport(context),
          ),
        ],
        if (r.local) ...[
          const SizedBox(height: 12),
          const NoticeBox(
            icon: CupertinoIcons.cloud_upload,
            title: 'Pendiente de sincronizar',
            message: 'Guardada en este teléfono. Se enviará al organizador cuando la app se conecte con la plataforma.',
          ),
        ],
        const SizedBox(height: 24),
        const SectionTitle(title: 'Progreso', accent: 'de la inscripción'),
        Panel(child: StageTracker(registration: r)),
        const SizedBox(height: 24),
        SectionTitle(
          title: 'Claves',
          accent: 'de sala',
          lead: r.credentials.isEmpty
              ? null
              : 'Se publican 15 minutos antes de cada partida. No las compartas fuera de tu escuadra.',
        ),
        if (r.credentials.isEmpty)
          const EmptyState(
            icon: CupertinoIcons.lock_shield,
            title: 'Aún sin salas',
            message: 'Cuando tu inscripción sea aceptada y se acerque la partida, aquí verás el ID y la clave.',
          )
        else
          for (final c in r.credentials) ...[
            _CredentialCard(credential: c),
            const SizedBox(height: 10),
          ],
        const SizedBox(height: 14),
        const SectionTitle(title: 'Cronograma', accent: 'de la escuadra'),
        if (r.schedule.isEmpty)
          const EmptyState(
            icon: CupertinoIcons.calendar_today,
            title: 'Por publicar',
            message: 'El cronograma se publica al aceptar la inscripción.',
          )
        else
          Panel(accent: false, child: _Timeline(entries: r.schedule)),
        const SizedBox(height: 24),
        SectionTitle(
          title: 'Integrantes',
          accent: '${r.verifiedCount}/${r.members.length}',
          lead: 'Toca a un integrante para ver su cronograma personal.',
        ),
        for (final m in r.members) ...[
          _MemberTile(member: m),
          const SizedBox(height: 8),
        ],
        if (r.local) ...[
          const SizedBox(height: 14),
          Center(
            child: TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: RunaColors.danger),
              onPressed: () async {
                await state.account.removeLocalRegistration(r.code);
                if (context.mounted) showRunaSnack(context, 'Borrador eliminado');
              },
              icon: const Icon(CupertinoIcons.trash, size: 18),
              label: const Text('ELIMINAR BORRADOR'),
            ),
          ),
        ],
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.registration});

  final Registration registration;

  @override
  Widget build(BuildContext context) {
    final r = registration;
    final tone = switch (r.stage) {
      RegistrationStage.submitted => TagTone.info,
      RegistrationStage.validating => TagTone.warn,
      _ => TagTone.ok,
    };
    return InkPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 54,
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: RunaColors.goldGradient,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  r.team.isEmpty ? 'RF' : r.team.substring(0, 1).toUpperCase(),
                  style: const TextStyle(fontFamily: kHeroFont, fontSize: 28, color: RunaColors.ink),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.team.toUpperCase(),
                      style: const TextStyle(
                        fontFamily: kDisplayFont,
                        fontWeight: FontWeight.w700,
                        fontSize: 21,
                        height: 1.05,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      [r.eventName, r.canton].where((s) => s.isNotEmpty).join(' · '),
                      style: const TextStyle(fontSize: 12.5, color: RunaColors.onInkMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Flexible(child: Tag(label: r.stage.label, tone: tone)),
              const SizedBox(width: 10),
              if (r.code.isNotEmpty)
                Flexible(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: r.code));
                        showRunaSnack(context, 'Código copiado');
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                r.code,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: kDisplayFont,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  letterSpacing: 1.4,
                                  color: RunaColors.gold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(CupertinoIcons.doc_on_doc, size: 15, color: RunaColors.onInkMuted),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: r.progress,
              minHeight: 8,
              backgroundColor: const Color(0x26ffffff),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${(r.progress * 100).round()}% COMPLETADO · ${r.stage.hint}',
            style: const TextStyle(fontSize: 12, color: RunaColors.onInkMuted),
          ),
        ],
      ),
    );
  }
}

class _CredentialCard extends StatefulWidget {
  const _CredentialCard({required this.credential});

  final MatchCredential credential;

  @override
  State<_CredentialCard> createState() => _CredentialCardState();
}

class _CredentialCardState extends State<_CredentialCard> {
  bool _visible = false;

  void _copy(String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    HapticFeedback.lightImpact();
    showRunaSnack(context, '$label copiado');
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.credential;
    final header = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.match.toUpperCase(), style: Theme.of(context).textTheme.titleMedium),
              Text(
                [c.map, c.time].where((s) => s.isNotEmpty).join(' · '),
                style: const TextStyle(fontSize: 12.5, color: RunaColors.muted),
              ),
            ],
          ),
        ),
        c.published
            ? const Tag(label: 'Publicada', tone: TagTone.ok, icon: CupertinoIcons.lock_open_fill)
            : const Tag(label: 'Pendiente', tone: TagTone.neutral, icon: CupertinoIcons.lock),
      ],
    );

    if (!c.published) {
      return Panel(accent: false, padding: const EdgeInsets.all(14), child: header);
    }

    return Panel(
      padding: const EdgeInsets.all(14),
      borderColor: RunaColors.gold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _CodeBox(label: 'ID de sala', value: c.roomId, onCopy: () => _copy('ID de sala', c.roomId))),
              const SizedBox(width: 8),
              Expanded(
                child: _CodeBox(
                  label: 'Clave',
                  value: _visible ? c.password : '•' * c.password.length.clamp(4, 8),
                  onCopy: () => _copy('Clave', c.password),
                  trailing: IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: _visible ? 'Ocultar clave' : 'Mostrar clave',
                    onPressed: () => setState(() => _visible = !_visible),
                    icon: Icon(_visible ? CupertinoIcons.eye_slash : CupertinoIcons.eye, size: 18, color: RunaColors.onInkMuted),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CodeBox extends StatelessWidget {
  const _CodeBox({required this.label, required this.value, required this.onCopy, this.trailing});

  final String label;
  final String value;
  final VoidCallback onCopy;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: RunaColors.ink,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onCopy,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label.toUpperCase(),
                      style: const TextStyle(
                        fontFamily: kDisplayFont,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                        letterSpacing: 1.2,
                        color: RunaColors.gold,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value,
                        style: const TextStyle(
                          fontFamily: kDisplayFont,
                          fontWeight: FontWeight.w700,
                          fontSize: 21,
                          letterSpacing: 1.6,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              trailing ?? const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(CupertinoIcons.doc_on_doc, size: 17, color: RunaColors.onInkMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.entries});

  final List<ScheduleEntry> entries;

  @override
  Widget build(BuildContext context) {
    final headers = <bool>[];
    String? lastDay;
    for (final e in entries) {
      headers.add(e.dateLabel != lastDay);
      lastDay = e.dateLabel;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < entries.length; i++) ...[
          if (headers[i] && entries[i].dateLabel.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6, top: 2),
              child: Text(
                entries[i].dateLabel.toUpperCase(),
                style: const TextStyle(
                  fontFamily: kDisplayFont,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  letterSpacing: 1.3,
                  color: RunaColors.goldText,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 58,
                  child: Text(
                    entries[i].time.isEmpty ? '—' : entries[i].time,
                    style: const TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w700, fontSize: 17, color: RunaColors.ink),
                  ),
                ),
                Container(
                  width: 3,
                  height: 34,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(color: RunaColors.gold, borderRadius: BorderRadius.circular(3)),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(entries[i].activity, style: const TextStyle(fontSize: 14.5, color: RunaColors.text)),
                      if (entries[i].map.isNotEmpty || entries[i].room.isNotEmpty)
                        Text(
                          [if (entries[i].map.isNotEmpty) 'Mapa: ${entries[i].map}', entries[i].room].where((s) => s.isNotEmpty).join(' · '),
                          style: const TextStyle(fontSize: 12.5, color: RunaColors.muted),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({required this.member});

  final Member member;

  @override
  Widget build(BuildContext context) {
    final m = member;
    return Panel(
      accent: false,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(m.name.toUpperCase(), style: Theme.of(context).textTheme.headlineSmall),
                Text(
                  [m.role, if (m.uid.isNotEmpty) 'UID ${m.uid}'].join(' · '),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                const SectionTitle(title: 'Cronograma', accent: 'personal'),
                if (m.schedule.isEmpty)
                  const Text('Sin actividades personales. Sigue el cronograma de la escuadra.')
                else
                  Panel(accent: false, child: _Timeline(entries: m.schedule)),
              ],
            ),
          ),
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: RunaColors.ink,
            child: Text(
              m.initials,
              style: const TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w700, color: RunaColors.gold, fontSize: 15),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.name, style: Theme.of(context).textTheme.titleSmall),
                Text(
                  [m.role, m.uid.isEmpty ? 'UID pendiente' : 'UID ${m.uid}'].where((s) => s.isNotEmpty).join(' · '),
                  style: const TextStyle(fontSize: 12.5, color: RunaColors.muted),
                ),
              ],
            ),
          ),
          if (m.schedule.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Badge(
                label: Text('${m.schedule.length}'),
                backgroundColor: RunaColors.ink,
                textColor: RunaColors.gold,
                child: const Icon(CupertinoIcons.calendar_today, size: 20, color: RunaColors.muted),
              ),
            ),
          m.verified
              ? const Tag(label: 'Verificado', tone: TagTone.ok, icon: CupertinoIcons.checkmark_seal_fill)
              : const Tag(label: 'Pendiente', tone: TagTone.warn),
        ],
      ),
    );
  }
}
