import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../models.dart';
import '../runa_api.dart';
import '../theme.dart';
import 'widgets.dart';

/// Mensajería con el equipo de soporte de Runa Fire: con sesión de Gmail los mensajes llegan a «Mensajes de la app»
/// del panel y las respuestas de la organización aparecen aquí (se consulta cada pocos segundos mientras está abierta).
class SupportPage extends StatefulWidget {
  const SupportPage({super.key});

  @override
  State<SupportPage> createState() => _SupportPageState();
}

class _SupportPageState extends State<SupportPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  Timer? _poll;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _tick();
  }

  /// Consulta seguido al abrir y tras escribir; si no hay respuestas nuevas espera más (hasta 10 s).
  int _idle = 0;
  int _seen = -1;

  void _tick() async {
    final state = RunaScope.of(context);
    await state.refreshSupport();
    if (!mounted) return;
    final count = state.account.chat.length;
    _idle = count != _seen ? 0 : _idle + 1;
    _seen = count;
    _poll = Timer(Duration(seconds: _idle < 5 ? 2 : (_idle < 15 ? 4 : 10)), _tick);
  }

  @override
  void dispose() {
    _poll?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty) return;
    _input.clear();
    final state = RunaScope.of(context);
    final code = state.primaryRegistration?.code;
    final withCode = preset == null || code == null || code.isEmpty ? text : '$text (código $code)';
    try {
      await state.sendSupport(withCode);
    } on RunaApiException catch (error) {
      _input.text = text;
      if (mounted) showRunaSnack(context, error.message, error: true);
      return;
    }
    _toBottom();
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
  }

  void _showFaq(Faq faq) {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(faq.question, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),
              Text(faq.answer, style: Theme.of(context).textTheme.bodyLarge),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _send(faq.question);
                },
                icon: const Icon(CupertinoIcons.chat_bubble, size: 18),
                label: const Text('AÚN NECESITO AYUDA'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = RunaScope.of(context);
    final content = state.content!;
    final messages = state.account.chat.reversed.toList(growable: false);
    final hours = content.brand.supportHours;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            const CircleAvatar(
              radius: 18,
              backgroundColor: RunaColors.ink,
              backgroundImage: AssetImage(kRunaEmblem),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('SOPORTE RUNA FIRE'),
                  Text(
                    hours.isEmpty ? 'Equipo organizador' : hours,
                    style: const TextStyle(fontFamily: kBodyFont, fontSize: 11.5, color: RunaColors.muted, letterSpacing: 0),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (messages.isNotEmpty && !state.supportConnected)
            PopupMenuButton<String>(
              onSelected: (_) => state.account.clearChat(),
              itemBuilder: (context) => const [PopupMenuItem(value: 'clear', child: Text('Borrar conversación'))],
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: messages.isEmpty
                ? ListView(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                    children: [
                      const _Bubble(
                        message: null,
                        text: '¡Hola! 👋 Somos el equipo de Runa Fire. Cuéntanos tu duda sobre inscripciones, salas, horarios o premios.',
                      ),
                      if (content.faqs.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        const SectionTitle(title: 'Preguntas', accent: 'frecuentes'),
                        for (final faq in content.faqs)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Panel(
                              accent: false,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              onTap: () => _showFaq(faq),
                              child: Row(
                                children: [
                                  const Icon(CupertinoIcons.question_circle, color: RunaColors.goldText, size: 20),
                                  const SizedBox(width: 10),
                                  Expanded(child: Text(faq.question, style: const TextStyle(fontSize: 14))),
                                  const Icon(CupertinoIcons.chevron_right, color: RunaColors.faint),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ],
                  )
                : ListView.builder(
                    controller: _scroll,
                    reverse: true,
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    itemCount: messages.length,
                    itemBuilder: (context, index) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _Bubble(message: messages[index], text: messages[index].text),
                    ),
                  ),
          ),
          if (content.faqs.isNotEmpty && messages.isNotEmpty)
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: content.faqs.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) => ActionChip(
                  label: Text(content.faqs[index].question, style: const TextStyle(fontSize: 12.5)),
                  backgroundColor: RunaColors.card,
                  side: const BorderSide(color: RunaColors.lineStrong),
                  shape: const StadiumBorder(),
                  onPressed: () => _showFaq(content.faqs[index]),
                ),
              ),
            ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              decoration: const BoxDecoration(
                color: RunaColors.card,
                border: Border(top: BorderSide(color: RunaColors.line)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: 'Escribe tu mensaje…',
                        isDense: true,
                        fillColor: RunaColors.paper,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: RunaColors.line)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: RunaColors.line)),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: RunaColors.gold, width: 2)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    tooltip: 'Enviar',
                    style: IconButton.styleFrom(backgroundColor: RunaColors.gold, foregroundColor: RunaColors.ink),
                    onPressed: _send,
                    icon: const Icon(CupertinoIcons.paperplane_fill),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.text});

  final ChatMessage? message;
  final String text;

  @override
  Widget build(BuildContext context) {
    final mine = message?.fromUser ?? false;
    final at = message?.at;
    final time = at == null ? '' : '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          decoration: BoxDecoration(
            color: mine ? RunaColors.goldSoft : RunaColors.card,
            border: mine ? null : Border.all(color: RunaColors.line),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(mine ? 18 : 4),
              bottomRight: Radius.circular(mine ? 4 : 18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                text,
                style: TextStyle(fontSize: 14.5, height: 1.4, color: mine ? Colors.white : RunaColors.text),
              ),
              if (time.isNotEmpty || (message?.automatic ?? false))
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    [if (message?.automatic ?? false) 'Respuesta automática', time].where((s) => s.isNotEmpty).join(' · '),
                    style: TextStyle(fontSize: 10.5, color: mine ? RunaColors.onInkMuted : RunaColors.faint),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
