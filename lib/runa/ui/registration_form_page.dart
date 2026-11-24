import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import 'app_shell.dart';
import 'widgets.dart';
import 'profile_page.dart' show kNapoCantons;

/// Inscripción en 3 pasos (como el asistente de la web): escuadra,
/// integrantes y confirmación.
class RegistrationFormPage extends StatefulWidget {
  const RegistrationFormPage({super.key, required this.event});

  final EventItem event;

  @override
  State<RegistrationFormPage> createState() => _RegistrationFormPageState();
}

class _MemberFields {
  _MemberFields(this.role);

  final String role;
  final name = TextEditingController();
  final uid = TextEditingController();

  void dispose() {
    name.dispose();
    uid.dispose();
  }
}

class _RegistrationFormPageState extends State<RegistrationFormPage> {
  final _teamForm = GlobalKey<FormState>();
  final _membersForm = GlobalKey<FormState>();
  final _team = TextEditingController();
  final _phone = TextEditingController();
  String? _canton;
  late final List<_MemberFields> _members;
  bool _accepted = false;
  bool _sending = false;
  int _step = 0;

  static const _cantons = kNapoCantons;
  bool _prefilled = false;

  bool get _solo => widget.event.modality.toLowerCase().contains('1v1');

  @override
  void initState() {
    super.initState();
    _members = _solo
        ? [_MemberFields('Jugador')]
        : [
            _MemberFields('Capitán'),
            _MemberFields('Integrante 2'),
            _MemberFields('Integrante 3'),
            _MemberFields('Integrante 4'),
            _MemberFields('Suplente (opcional)'),
          ];
  }

  /// Completa al capitán (o jugador 1v1) con el ID vinculado en el perfil.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prefilled) return;
    _prefilled = true;
    final profile = RunaScope.of(context).account.profile;
    if (profile == null || !profile.linked) return;
    _members.first.name.text = profile.nickname;
    _members.first.uid.text = profile.gameId;
    if (profile.phone.isNotEmpty) _phone.text = profile.phone;
    if (_cantons.contains(profile.canton)) _canton = profile.canton;
  }

  @override
  void dispose() {
    _team.dispose();
    _phone.dispose();
    for (final member in _members) {
      member.dispose();
    }
    super.dispose();
  }

  void _next() {
    final form = _step == 0 ? _teamForm : _membersForm;
    if (!(form.currentState?.validate() ?? false)) {
      HapticFeedback.heavyImpact();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _step++);
  }

  Future<void> _submit() async {
    if (!_accepted) {
      showRunaSnack(context, 'Acepta el reglamento para continuar', error: true);
      return;
    }
    setState(() => _sending = true);
    final state = RunaScope.of(context);
    final members = [
      for (final m in _members)
        if (m.name.text.trim().isNotEmpty)
          Member(
            name: m.name.text.trim(),
            uid: m.uid.text.trim(),
            role: m.role.replaceAll(' (opcional)', ''),
            verified: false,
          ),
    ];
    final registration = await state.account.submitRegistration(
      Registration(
        code: '',
        team: _solo ? members.first.name : _team.text.trim(),
        eventId: widget.event.id,
        eventName: widget.event.name,
        captainPhone: _phone.text.trim(),
        canton: _canton ?? '',
        stage: RegistrationStage.submitted,
        members: members,
      ),
    );
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(CupertinoIcons.checkmark_circle_fill, color: RunaColors.ok, size: 48),
        title: const Text('¡INSCRIPCIÓN ENVIADA!', textAlign: TextAlign.center, style: TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Guarda tu código. El equipo organizador validará los datos y verás el avance en «Mi inscripción».',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: RunaColors.ink, borderRadius: BorderRadius.circular(12)),
              child: Column(
                children: [
                  const Text('CÓDIGO', style: TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w700, color: RunaColors.gold, letterSpacing: 1.4, fontSize: 12)),
                  SelectableText(
                    registration.code,
                    style: const TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w700, color: Colors.white, fontSize: 24, letterSpacing: 2),
                  ),
                ],
              ),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          CutButton(label: 'Ver mi inscripción', onPressed: () => Navigator.of(context).pop()),
        ],
      ),
    );
    if (!mounted) return;
    ShellScope.go(context, RunaTab.registration);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('INSCRIPCIÓN')),
      body: SafeArea(
        child: Column(
          children: [
            PageBody(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.event.name.toUpperCase(), style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 10),
                  _Steps(current: _step, labels: _solo ? const ['Jugador', 'Datos', 'Confirmar'] : const ['Escuadra', 'Integrantes', 'Confirmar']),
                ],
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                child: SingleChildScrollView(
                  key: ValueKey(_step),
                  child: PageBody(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                    child: switch (_step) {
                      0 => _teamStep(),
                      1 => _membersStep(),
                      _ => _confirmStep(),
                    },
                  ),
                ),
              ),
            ),
            PageBody(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
              child: Row(
                children: [
                  if (_step > 0)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _sending ? null : () => setState(() => _step--),
                        child: const Text('ATRÁS'),
                      ),
                    ),
                  if (_step > 0) const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: CutButton(
                      label: _step < 2 ? 'Continuar' : (_sending ? 'Enviando…' : 'Enviar inscripción'),
                      icon: _step < 2 ? CupertinoIcons.arrow_right : CupertinoIcons.paperplane_fill,
                      expand: true,
                      onPressed: _sending ? null : (_step < 2 ? _next : _submit),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _teamStep() {
    return Form(
      key: _teamForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_solo) ...[
            TextFormField(
              controller: _team,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'NOMBRE DE LA ESCUADRA', prefixIcon: Icon(CupertinoIcons.shield)),
              validator: (v) => (v ?? '').trim().length < 3 ? 'Mínimo 3 caracteres' : null,
            ),
            const SizedBox(height: 14),
          ],
          DropdownButtonFormField<String>(
            value: _canton,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'CANTÓN', prefixIcon: Icon(CupertinoIcons.map)),
            items: [for (final c in _cantons) DropdownMenuItem(value: c, child: Text(c))],
            onChanged: (v) => setState(() => _canton = v),
            validator: (v) => v == null ? 'Elige tu cantón' : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]'))],
            decoration: InputDecoration(
              labelText: _solo ? 'WHATSAPP' : 'WHATSAPP DEL CAPITÁN',
              hintText: '09xx xxx xxx',
              prefixIcon: const Icon(CupertinoIcons.phone),
            ),
            validator: (v) => (v ?? '').replaceAll(RegExp(r'\D'), '').length < 9 ? 'Número no válido' : null,
          ),
          const SizedBox(height: 16),
          const NoticeBox(
            icon: CupertinoIcons.info_circle,
            title: 'Para qué usamos el número',
            message: 'Solo para avisos del torneo: validación, claves de sala y cambios de horario.',
          ),
        ],
      ),
    );
  }

  Widget _membersStep() {
    return Form(
      key: _membersForm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < _members.length; i++) ...[
            Panel(
              padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
              accent: i == 0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(_members[i].role.toUpperCase(), style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _members[i].name,
                    decoration: const InputDecoration(labelText: 'NICK EN EL JUEGO', isDense: true),
                    validator: (v) {
                      final optional = _members[i].role.contains('opcional');
                      if (optional) return null;
                      return (v ?? '').trim().isEmpty ? 'Obligatorio' : null;
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _members[i].uid,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(12)],
                    decoration: const InputDecoration(labelText: 'UID DE FREE FIRE', isDense: true),
                    validator: (v) {
                      final optional = _members[i].role.contains('opcional');
                      final value = (v ?? '').trim();
                      if (optional && value.isEmpty) return null;
                      return value.length < 6 ? 'UID no válido' : null;
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  Widget _confirmStep() {
    final filled = _members.where((m) => m.name.text.trim().isNotEmpty).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_solo) Text(_team.text.trim().toUpperCase(), style: Theme.of(context).textTheme.titleLarge),
              Text('${_canton ?? ''} · ${_phone.text.trim()}', style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 10),
              const Divider(),
              for (final m in filled)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(child: Text(m.name.text.trim(), style: const TextStyle(fontSize: 15))),
                      Text('UID ${m.uid.text.trim()}', style: const TextStyle(fontSize: 12.5, color: RunaColors.muted)),
                      const SizedBox(width: 8),
                      Tag(label: m.role.replaceAll(' (opcional)', '')),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Material(
          color: RunaColors.card,
          borderRadius: BorderRadius.circular(kRunaRadiusSm),
          child: CheckboxListTile(
            value: _accepted,
            onChanged: (v) => setState(() => _accepted = v ?? false),
            activeColor: RunaColors.gold,
            checkColor: RunaColors.ink,
            controlAffinity: ListTileControlAffinity.leading,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(kRunaRadiusSm),
              side: const BorderSide(color: RunaColors.line),
            ),
            title: const Text('Acepto el reglamento y confirmo que los UID son correctos.', style: TextStyle(fontSize: 14)),
          ),
        ),
        const SizedBox(height: 14),
        const NoticeBox(
          icon: CupertinoIcons.cloud_bolt,
          title: 'Sin conexión a la plataforma (pendiente)',
          message: 'La inscripción se guarda en este teléfono y se enviará automáticamente cuando la app se conecte con la web.',
        ),
      ],
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.current, required this.labels});

  final int current;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: i == current ? RunaColors.ink : (i < current ? RunaColors.gold : RunaColors.soft),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  Text(
                    '${i + 1}',
                    style: TextStyle(
                      fontFamily: kDisplayFont,
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                      height: 1,
                      color: i == current ? RunaColors.gold : (i < current ? RunaColors.ink : RunaColors.faint),
                    ),
                  ),
                  Text(
                    labels[i].toUpperCase(),
                    style: TextStyle(
                      fontFamily: kDisplayFont,
                      fontWeight: FontWeight.w700,
                      fontSize: 11.5,
                      letterSpacing: 0.6,
                      color: i == current ? Colors.white : (i < current ? RunaColors.ink : RunaColors.muted),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
