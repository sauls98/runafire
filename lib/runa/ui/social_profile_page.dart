import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../runa_api.dart';
import '../theme.dart';
import 'feed_pages.dart';
import 'discover_page.dart';
import 'friends_page.dart';
import 'premium.dart';
import 'widgets.dart';

const _gold = Color(0xffffd56a);
const _cardGradient = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xff2a1f0a), Color(0xff0d0900)]);

BoxDecoration _hud({bool glow = false}) => BoxDecoration(
      gradient: _cardGradient,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: RunaColors.gold.withOpacity(glow ? 0.75 : 0.32)),
      boxShadow: [BoxShadow(color: RunaColors.gold.withOpacity(glow ? 0.25 : 0.1), blurRadius: 22, offset: const Offset(0, 8))],
    );

/// «Mi perfil social»: así me ven los demás jugadores en Descubrir y en mi perfil. Fotos, descripción, qué busco,
/// mis gustos y mi perfil gamer. Pensado para conocer gente para jugar y armar escuadra.
class MySocialProfilePage extends StatefulWidget {
  const MySocialProfilePage({super.key});

  @override
  State<MySocialProfilePage> createState() => _MySocialProfilePageState();
}

class _MySocialProfilePageState extends State<MySocialProfilePage> {
  MySocialProfile? _data;
  String? _error;
  bool _started = false;
  bool _saving = false;
  bool _uploading = false;

  final _bio = TextEditingController();
  final _character = TextEditingController();
  final _status = TextEditingController();
  final _weapon = TextEditingController();
  String? _style;
  String? _device;
  String _colorKey = 'oro';
  Set<String> _lookingFor = {};
  Set<String> _interests = {};
  String? _role;
  String? _mode;
  String? _rank;
  String? _playTime;
  bool _discoverable = true;
  bool _dating = false;
  bool _birthday = false;
  bool _accountVerified = false;
  final _tiktok = TextEditingController();
  final _instagram = TextEditingController();
  bool _canDate = false;
  List<ProfilePhoto> _photos = const [];

  String get _token => RunaScope.of(context).account.session?.apiToken ?? '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  @override
  void dispose() {
    _bio.dispose();
    _character.dispose();
    _status.dispose();
    _tiktok.dispose();
    _instagram.dispose();
    _weapon.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await RunaScope.of(context).api.mySocialProfile(_token);
      if (!mounted) return;
      final p = data.profile;
      setState(() {
        _data = data;
        _photos = data.photos;
        _bio.text = p.bio;
        _character.text = p.character ?? '';
        _lookingFor = {...p.lookingFor};
        _interests = {...p.interests};
        _role = p.role;
        _mode = p.mode;
        _rank = p.rank;
        _playTime = p.playTime;
        _discoverable = p.discoverable;
        _dating = p.datingEnabled ?? false;
        _birthday = p.showBirthday ?? false;
        _tiktok.text = p.tiktok ?? '';
        _instagram.text = p.instagram ?? '';
        _accountVerified = p.accountVerified;
        _canDate = kDatingFeature && p.canDate;
        _status.text = p.status;
        _weapon.text = p.weapon;
        _style = p.style;
        _device = p.device;
        _colorKey = p.colorKey;
      });
    } on RunaApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await RunaScope.of(context).api.updateSocialProfile(
            _token,
            SocialProfile(
              bio: _bio.text.trim(),
              lookingFor: _lookingFor.toList(),
              interests: _interests.toList(),
              role: _role,
              mode: _mode,
              rank: _rank,
              playTime: _playTime,
              character: _character.text.trim(),
              discoverable: _discoverable,
              datingEnabled: _canDate ? _dating : null,
              showBirthday: _birthday,
              tiktok: _tiktok.text.trim(),
              instagram: _instagram.text.trim(),
              status: _status.text.trim(),
              style: _style,
              device: _device,
              weapon: _weapon.text.trim(),
              colorKey: _colorKey,
            ),
          );
      HapticFeedback.mediumImpact();
      if (mounted) showRunaSnack(context, 'Perfil guardado. Así te verán en Descubrir.');
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addPhoto() async {
    final cropped = await pickAndCropImage(context, title: 'Foto para tu perfil', aspectRatio: 4 / 5);
    if (cropped == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      final photos = await RunaScope.of(context).api.uploadProfilePhoto(_token, cropped, filename: 'perfil.png');
      HapticFeedback.mediumImpact();
      if (mounted) setState(() => _photos = photos);
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _deletePhoto(ProfilePhoto photo) async {
    try {
      final photos = await RunaScope.of(context).api.deleteProfilePhoto(_token, photo.id);
      if (mounted) setState(() => _photos = photos);
    } on RunaApiException catch (error) {
      if (mounted) showRunaSnack(context, error.message, error: true);
    }
  }

  void _toggle(Set<String> set, String value, {int max = 99}) {
    setState(() {
      if (set.contains(value)) {
        set.remove(value);
      } else if (set.length < max) {
        set.add(value);
        HapticFeedback.selectionClick();
      } else {
        showRunaSnack(context, 'Puedes elegir hasta $max.', error: true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final options = data?.options ?? const SocialOptions();
    final nickname = data?.nickname ?? '';

    return Scaffold(
      backgroundColor: RunaColors.ink,
      appBar: AppBar(
        backgroundColor: RunaColors.ink,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: _gold),
        titleTextStyle: const TextStyle(fontFamily: kDisplayFont, color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 0.5),
        title: const Text('EDITAR MI PERFIL'),
        actions: [
          IconButton(
            tooltip: 'Ver cómo me ven',
            icon: const Icon(CupertinoIcons.eye),
            onPressed: () {
              final id = data?.myId ?? 0;
              if (id > 0) pushPage(context, PlayerProfilePage(playerId: id));
            },
          ),
        ],
      ),
      body: data == null
          ? Center(child: _error != null ? Text(_error!, style: const TextStyle(color: Colors.white70)) : const CircularProgressIndicator(color: RunaColors.gold))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: _hud(glow: true),
                  child: Row(children: [
                    const Icon(CupertinoIcons.flame_fill, color: _gold, size: 34),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(nickname.isEmpty ? 'Tu perfil' : nickname, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
                        Text('Conoce gente de la Amazonía para jugar, armar escuadra y competir.', style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13)),
                      ]),
                    ),
                  ]),
                ),
                _Section(
                  title: 'MIS FOTOS',
                  hint: 'Hasta 6. Salen en Descubrir y en tu perfil; tus amigos pueden reaccionar. La organización las revisa.',
                  child: GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 0.75,
                    children: [
                      for (final photo in _photos)
                        Stack(fit: StackFit.expand, children: [
                          ClipRRect(borderRadius: BorderRadius.circular(14), child: Image(image: CachedNetworkImageProvider(photo.thumb), fit: BoxFit.cover)),
                          if (photo.reactions.total > 0)
                            Positioned(
                              left: 6,
                              bottom: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(12)),
                                child: Text('${photo.reactions.top.join()} ${photo.reactions.total}', style: const TextStyle(color: Colors.white, fontSize: 12)),
                              ),
                            ),
                          Positioned(
                            top: 2,
                            right: 2,
                            child: IconButton.filledTonal(iconSize: 18, tooltip: 'Borrar', onPressed: () => _deletePhoto(photo), icon: const Icon(CupertinoIcons.trash)),
                          ),
                        ]),
                      if (_photos.length < 6)
                        InkWell(
                          key: const ValueKey('social-add-photo'),
                          borderRadius: BorderRadius.circular(14),
                          onTap: _uploading ? null : _addPhoto,
                          child: Container(
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: RunaColors.gold, width: 2), color: RunaColors.gold.withOpacity(0.08)),
                            child: Center(child: _uploading ? const CircularProgressIndicator(color: RunaColors.gold) : const Icon(CupertinoIcons.plus, color: _gold, size: 34)),
                          ),
                        ),
                    ],
                  ),
                ),
                _Section(
                  title: 'MI FRASE',
                  child: TextField(
                    key: const ValueKey('social-status'),
                    controller: _status,
                    maxLength: 60,
                    style: const TextStyle(color: Colors.white),
                    decoration: _input('Ej. «Booyah o nada» 🔥'),
                  ),
                ),
                _Section(
                  title: _accountVerified ? 'MIS REDES · ✅ VERIFICADAS' : 'MIS REDES',
                  child: Column(children: [
                    TextField(
                      key: const ValueKey('social-tiktok'),
                      controller: _tiktok,
                      maxLength: 31,
                      style: const TextStyle(color: Colors.white),
                      decoration: _input('Usuario de TikTok (ej. @tuapodo)').copyWith(counterText: '', prefixIcon: const Icon(Icons.music_note, color: _gold)),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const ValueKey('social-instagram'),
                      controller: _instagram,
                      maxLength: 31,
                      style: const TextStyle(color: Colors.white),
                      decoration: _input('Usuario de Instagram').copyWith(counterText: '', prefixIcon: const Icon(Icons.camera_alt_outlined, color: _gold)),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _accountVerified
                          ? 'La organización verificó tus redes. Si las cambias, se revisan de nuevo.'
                          : 'La organización revisa que tus redes sean reales y te da la insignia dorada de cuenta verificada.',
                      style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12.5),
                    ),
                  ]),
                ),
                _Section(
                  title: 'COLOR DE MI PERFIL',
                  child: Wrap(spacing: 10, runSpacing: 10, children: [
                    for (final (key, hex) in options.colors)
                      GestureDetector(
                        onTap: () => setState(() => _colorKey = key),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(int.parse('ff${hex.replaceAll('#', '')}', radix: 16)),
                            border: Border.all(color: _colorKey == key ? Colors.white : Colors.transparent, width: 3),
                          ),
                          child: _colorKey == key ? const Icon(CupertinoIcons.checkmark, color: Colors.white, size: 18) : null,
                        ),
                      ),
                  ]),
                ),
                _Section(
                  title: 'SOBRE MÍ',
                  child: TextField(
                    key: const ValueKey('social-bio'),
                    controller: _bio,
                    maxLength: 300,
                    maxLines: 4,
                    minLines: 3,
                    style: const TextStyle(color: Colors.white),
                    decoration: _input('Cuéntales cómo juegas, de dónde eres y qué buscas…'),
                  ),
                ),
                _Section(
                  title: 'QUÉ BUSCO',
                  child: Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final (key, label) in options.lookingFor) _GamerChip(label: label, selected: _lookingFor.contains(key), onTap: () => _toggle(_lookingFor, key, max: 6)),
                  ]),
                ),
                _Section(
                  title: 'PERFIL GAMER',
                  child: Column(children: [
                    _Picker(label: 'Rol', icon: CupertinoIcons.scope, value: _role, options: options.roles, onChanged: (v) => setState(() => _role = v)),
                    _Picker(label: 'Rango', icon: CupertinoIcons.rosette, value: _rank, options: options.ranks, onChanged: (v) => setState(() => _rank = v)),
                    _Picker(label: 'Modo favorito', icon: CupertinoIcons.game_controller, value: _mode, options: options.modes, onChanged: (v) => setState(() => _mode = v)),
                    _Picker(label: 'Cuándo juego', icon: CupertinoIcons.clock, value: _playTime, options: options.playTimes, onChanged: (v) => setState(() => _playTime = v)),
                    _Picker(label: 'Estilo de juego', icon: CupertinoIcons.bolt_fill, value: _style, options: options.styles, onChanged: (v) => setState(() => _style = v)),
                    _Picker(label: 'Dispositivo', icon: CupertinoIcons.device_phone_portrait, value: _device, options: options.devices, onChanged: (v) => setState(() => _device = v)),
                    TextField(
                      controller: _weapon,
                      maxLength: 30,
                      style: const TextStyle(color: Colors.white),
                      decoration: _input('Arma favorita (ej. M1887, AWM)').copyWith(counterText: ''),
                    ),
                    const SizedBox(height: 8),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _character,
                      maxLength: 40,
                      style: const TextStyle(color: Colors.white),
                      decoration: _input('Personaje favorito (ej. Alok, Kelly, Chrono)').copyWith(counterText: ''),
                    ),
                  ]),
                ),
                _Section(
                  title: 'MIS GUSTOS · ${_interests.length}/12',
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final (group, items) in options.interestGroups) ...[
                      Padding(padding: const EdgeInsets.only(top: 6, bottom: 6), child: Text(group, style: TextStyle(color: Colors.white.withOpacity(0.6), fontWeight: FontWeight.w700))),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final item in items) _GamerChip(label: item, selected: _interests.contains(item), onTap: () => _toggle(_interests, item, max: 12)),
                      ]),
                    ],
                  ]),
                ),
                Container(
                  margin: const EdgeInsets.only(top: 14),
                  decoration: _hud(),
                  child: SwitchListTile(
                    value: _discoverable,
                    activeColor: RunaColors.gold,
                    onChanged: (v) => setState(() => _discoverable = v),
                    title: const Text('Mostrarme en Descubrir', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    subtitle: Text('Si lo apagas, solo te encuentran buscando tu apodo.', style: TextStyle(color: Colors.white.withOpacity(0.6))),
                  ),
                ),
                Container(
                  margin: const EdgeInsets.only(top: 14),
                  decoration: _hud(),
                  child: SwitchListTile(
                    key: const ValueKey('show-birthday'),
                    value: _birthday,
                    activeColor: RunaColors.gold,
                    onChanged: (v) => setState(() => _birthday = v),
                    title: const Text('🎂 Mostrar mi cumpleaños', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                    subtitle: Text('Solo el día y el mes, nunca el año.', style: TextStyle(color: Colors.white.withOpacity(0.6))),
                  ),
                ),
                if (_canDate)
                  Container(
                    margin: const EdgeInsets.only(top: 14),
                    decoration: _hud(),
                    child: SwitchListTile(
                      key: const ValueKey('dating-mode'),
                      value: _dating,
                      activeColor: const Color(0xffff4f7a),
                      onChanged: (v) => setState(() => _dating = v),
                      title: const Text('💘 Modo citas (solo +18)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      subtitle: Text('Apagado por defecto. Solo te ven y ves a otros mayores de 18 que también lo activaron.', style: TextStyle(color: Colors.white.withOpacity(0.6))),
                    ),
                  ),
                const SizedBox(height: 18),
                GradientButton(
                  key: const ValueKey('social-save'),
                  label: 'Guardar mi perfil',
                  busy: _saving,
                  leading: const Icon(CupertinoIcons.checkmark_seal_fill, color: Colors.white),
                  onPressed: _save,
                ),
              ],
            ),
    );
  }

  InputDecoration _input(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.white.withOpacity(0.4)),
        counterStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
        filled: true,
        fillColor: Colors.white.withOpacity(0.06),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.white.withOpacity(0.15))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: RunaColors.gold, width: 1.5)),
      );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.hint});

  final String title;
  final String? hint;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.all(16),
        decoration: _hud(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(color: _gold, fontSize: 12.5, fontWeight: FontWeight.w800, letterSpacing: 1.3)),
          if (hint != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(hint!, style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12.5))),
          const SizedBox(height: 10),
          child,
        ]),
      );
}

class _GamerChip extends StatelessWidget {
  const _GamerChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: selected ? RunaColors.goldGradient : null,
            color: selected ? null : Colors.white.withOpacity(0.06),
            border: Border.all(color: selected ? RunaColors.gold : Colors.white.withOpacity(0.2)),
          ),
          child: Text(label, style: TextStyle(color: selected ? RunaColors.ink : Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
        ),
      );
}

class _Picker extends StatelessWidget {
  const _Picker({required this.label, required this.icon, required this.value, required this.options, required this.onChanged});

  final String label;
  final IconData icon;
  final String? value;
  final List<String> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: DropdownButtonFormField<String>(
          value: options.contains(value) ? value : null,
          isExpanded: true,
          dropdownColor: RunaColors.ink2,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          iconEnabledColor: _gold,
          decoration: InputDecoration(
            labelText: label,
            labelStyle: TextStyle(color: Colors.white.withOpacity(0.6)),
            prefixIcon: Icon(icon, color: _gold),
            filled: true,
            fillColor: Colors.white.withOpacity(0.06),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: Colors.white.withOpacity(0.15))),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: RunaColors.gold, width: 1.5)),
          ),
          items: [
            const DropdownMenuItem<String>(value: null, child: Text('—')),
            for (final option in options) DropdownMenuItem(value: option, child: Text(option)),
          ],
          onChanged: onChanged,
        ),
      );
}

/// Bloque del perfil de otro jugador: descripción, qué busca, perfil gamer, gustos y lo que tienen en común.
class SocialProfileSection extends StatelessWidget {
  const SocialProfileSection({super.key, required this.profile, this.inCommon = const []});

  final SocialProfile profile;
  final List<String> inCommon;

  @override
  Widget build(BuildContext context) {
    if (profile.isEmpty && inCommon.isEmpty) return const SizedBox.shrink();
    Widget chips(List<String> items, {bool gold = false}) => Wrap(spacing: 6, runSpacing: 6, children: [
          for (final item in items)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: gold ? RunaColors.gold.withOpacity(0.2) : RunaColors.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: gold ? RunaColors.gold : RunaColors.line),
              ),
              child: Text(item, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (inCommon.isNotEmpty) ...[
        const SectionTitle(title: 'En', accent: 'común'),
        chips(inCommon, gold: true),
      ],
      if (profile.bio.isNotEmpty) ...[
        const SectionTitle(title: 'Sobre', accent: 'mí'),
        Text(profile.bio, style: const TextStyle(fontSize: 15, height: 1.45)),
      ],
      if (profile.lookingForText.isNotEmpty) ...[
        const SectionTitle(title: 'Qué', accent: 'busca'),
        chips(profile.lookingForText),
      ],
      if (profile.gamerTags.isNotEmpty) ...[
        const SectionTitle(title: 'Perfil', accent: 'gamer'),
        chips(profile.gamerTags),
      ],
      if (profile.interests.isNotEmpty) ...[
        const SectionTitle(title: 'Sus', accent: 'gustos'),
        chips(profile.interests),
      ],
    ]);
  }
}

/// Mi perfil gamer dentro de la pestaña Perfil (una sola página): fotos, frase, gustos, amigos y publicaciones, tal
/// como me ven los demás, con «Editar mi perfil».
class MyProfileShowcase extends StatefulWidget {
  const MyProfileShowcase({super.key});

  @override
  State<MyProfileShowcase> createState() => _MyProfileShowcaseState();
}

class _MyProfileShowcaseState extends State<MyProfileShowcase> {
  MySocialProfile? _data;
  bool _started = false;
  int _version = 0;

  String get _token => RunaScope.of(context).account.session?.apiToken ?? '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  Future<void> _load() async {
    if (_token.isEmpty) return;
    try {
      final data = await RunaScope.of(context).api.mySocialProfile(_token);
      if (mounted) {
        setState(() {
          _data = data;
          _version++;
        });
      }
    } on RunaApiException {
      // Sin conexión: se muestra solo el botón de editar.
    }
  }

  Future<void> _edit() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MySocialProfilePage()));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final p = data?.profile;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (p != null && p.status.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text('“${p.status}”', textAlign: TextAlign.center, style: const TextStyle(color: RunaColors.gold, fontSize: 16, fontStyle: FontStyle.italic, fontWeight: FontWeight.w600)),
          ),
        if (data != null && data.photos.isNotEmpty) ...[
          ProfilePhotosStrip(photos: data.photos, canReact: false),
          const SizedBox(height: 12),
        ],
        GradientButton(
          key: const ValueKey('edit-my-profile'),
          label: 'Editar mi perfil',
          leading: const Icon(CupertinoIcons.pencil, color: Colors.white),
          onPressed: _edit,
        ),
        if (p != null && (p.isEmpty && data!.photos.isEmpty))
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text('Agrega fotos, tu frase, tus gustos y tu rol: así te encuentran en RUNA MATCH y en la comunidad.',
                textAlign: TextAlign.center, style: TextStyle(color: RunaColors.muted)),
          ),
        if (p != null && !p.isEmpty) SocialProfileSection(profile: p),
        if (data != null && data.myId > 0) ProfileExtras(key: ValueKey('extras-$_version'), playerId: data.myId, nickname: data.nickname),
      ]),
    );
  }
}
