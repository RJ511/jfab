import 'dart:convert';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import 'mapa_picker_screen.dart';

import '../data/models/familia_ocorrencia.dart';
import '../data/models/contato.dart';
import '../data/models/ocorrencia.dart';
import '../data/models/tipo_ocorrencia.dart';
import '../data/providers/app_provider.dart';
import '../widgets/foto_grid.dart';

class NovaOcorrenciaScreen extends StatefulWidget {
  final Ocorrencia? ocorrenciaExistente;

  const NovaOcorrenciaScreen({super.key, this.ocorrenciaExistente});

  @override
  State<NovaOcorrenciaScreen> createState() => _NovaOcorrenciaScreenState();
}

class _NovaOcorrenciaScreenState extends State<NovaOcorrenciaScreen> {
  int _etapa = 0; // 0 = selecionar tipo, 1 = detalhes
  FamiliaOcorrencia? _familia;
  TipoOcorrencia? _tipo;

  final _formKey = GlobalKey<FormState>();
  final _assuntoCtrl = TextEditingController();
  final _textoCtrl = TextEditingController();
  final _locCtrl = TextEditingController();
  final _notasCtrl = TextEditingController();
  final _emailToCtrl = TextEditingController();
  final _emailCcCtrl = TextEditingController();

  List<String> _destinatarios = [];
  List<String> _cc = [];
  List<String> _fotos = [];
  Map<String, String?> _opcoes = {};
  String? _utilizadorId;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _assuntoCtrl.addListener(_rebuild);
    _textoCtrl.addListener(_rebuild);
    _locCtrl.addListener(_rebuild);
    final existente = widget.ocorrenciaExistente;
    if (existente != null) {
      final prov = context.read<AppProvider>();
      _utilizadorId = existente.utilizadorId;
      _assuntoCtrl.text = existente.assunto;
      _textoCtrl.text = existente.texto;
      _locCtrl.text = existente.localizacao ?? '';
      _notasCtrl.text = existente.notas ?? '';
      _destinatarios = List.from(existente.destinatarios);
      _cc = List.from(existente.cc);
      _fotos = List.from(existente.fotos);
      _familia = prov.familias
          .where((f) => f.id == existente.familiaId)
          .firstOrNull;
      _tipo = prov.tipos.where((t) => t.id == existente.tipoId).firstOrNull;
      _etapa = 1;
    } else {
      _utilizadorId = context.read<AppProvider>().utilizadorAtual?.id;
    }
  }

  @override
  void dispose() {
    _assuntoCtrl.dispose();
    _textoCtrl.dispose();
    _locCtrl.dispose();
    _notasCtrl.dispose();
    _emailToCtrl.dispose();
    _emailCcCtrl.dispose();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  bool get _podeEnviar =>
      _assuntoCtrl.text.trim().isNotEmpty &&
      _textoCtrl.text.trim().isNotEmpty &&
      _locCtrl.text.trim().isNotEmpty &&
      _destinatarios.isNotEmpty &&
      _opcoes.values.every((v) => v != null);

  void _selecionarTipo(FamiliaOcorrencia familia, TipoOcorrencia tipo) {
    setState(() {
      _familia = familia;
      _tipo = tipo;
      _assuntoCtrl.text = tipo.assuntoEmail;
      _textoCtrl.text = tipo.textoEmail;
      _destinatarios = List.from(tipo.destinatariosDefault);
      _cc = List.from(tipo.ccDefault);
      _opcoes = {for (final o in tipo.opcoes) o.placeholder: null};
      _etapa = 1;
    });
  }

  Future<void> _obterLocalizacao() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _mostrarSnack('Serviço de localização desativado.');
        return;
      }
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever ||
          perm == LocationPermission.denied) {
        _mostrarSnack('Permissão de localização negada.');
        return;
      }
      _mostrarSnack('A obter localização…', duration: 60);
      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 15),
          ),
        );
      } on TimeoutException {
        pos = await Geolocator.getLastKnownPosition();
      }
      if (pos == null) {
        _mostrarSnack('Não foi possível obter a posição atual.');
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        return;
      }
      final lat = pos.latitude.toStringAsFixed(6);
      final lon = pos.longitude.toStringAsFixed(6);
      final mapsUrl = 'https://maps.google.com/?q=$lat,$lon';

      // Reverse-geocode to get a human-readable address.
      String localizacao = '$lat, $lon\n$mapsUrl';
      try {
        final url = Uri.parse(
          'https://nominatim.openstreetmap.org/reverse'
          '?format=json&lat=$lat&lon=$lon&accept-language=pt&zoom=18',
        );
        final resp = await http.get(url, headers: {'User-Agent': 'JFAB/1.0'});
        if (resp.statusCode == 200) {
          final data = jsonDecode(resp.body) as Map<String, dynamic>;
          final morada = data['display_name'] as String?;
          if (morada != null && morada.isNotEmpty) {
            localizacao = '$morada\n$mapsUrl';
          }
        }
      } catch (_) {}

      if (mounted) {
        setState(() => _locCtrl.text = localizacao);
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
      }
    } catch (e) {
      _mostrarSnack('Erro ao obter localização. Verifique permissões no iOS.');
    }
  }

  Future<void> _abrirMapaExterno() async {
    // Parse any existing coordinates from the field to pre-centre the map.
    double? lat, lon;
    final existing = _locCtrl.text;
    final coordsMatch = RegExp(
      r'(-?\d+\.\d+)\s*,\s*(-?\d+\.\d+)',
    ).firstMatch(existing);
    if (coordsMatch != null) {
      lat = double.tryParse(coordsMatch.group(1)!);
      lon = double.tryParse(coordsMatch.group(2)!);
    }

    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => MapaPickerScreen(latitude: lat, longitude: lon),
      ),
    );
    if (result != null && mounted) {
      setState(() => _locCtrl.text = result);
    }
  }

  void _mostrarSnack(String msg, {int duration = 3}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        duration: Duration(seconds: duration),
      ),
    );
  }

  Future<void> _adicionarFoto(ImageSource fonte) async {
    final prov = context.read<AppProvider>();
    try {
      final path = await prov.capturarFoto(fonte);
      if (path != null) {
        setState(() => _fotos.add(path));
      }
    } catch (e) {
      _mostrarSnack('Erro ao obter fotografia: $e');
    }
  }

  void _removerFoto(int index) {
    setState(() => _fotos.removeAt(index));
  }

  void _addDestinatario() {
    final email = _emailToCtrl.text.trim();
    if (email.isEmpty || _destinatarios.contains(email)) {
      _emailToCtrl.clear();
      return;
    }
    if (!_validarEmail(email)) {
      _mostrarSnack('E-mail inválido.');
      return;
    }
    setState(() {
      _destinatarios.add(email);
      _emailToCtrl.clear();
    });
  }

  void _addCc() {
    final email = _emailCcCtrl.text.trim();
    if (email.isEmpty || _cc.contains(email)) {
      _emailCcCtrl.clear();
      return;
    }
    if (!_validarEmail(email)) {
      _mostrarSnack('E-mail inválido.');
      return;
    }
    setState(() {
      _cc.add(email);
      _emailCcCtrl.clear();
    });
  }

  bool _validarEmail(String email) {
    final re = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
    return re.hasMatch(email);
  }

  Future<void> _guardar({bool enviarEmail = false}) async {
    if (!_formKey.currentState!.validate()) return;
    if (_tipo == null || _familia == null) return;

    setState(() => _guardando = true);
    try {
      final prov = context.read<AppProvider>();
      final now = DateTime.now();
      final existente = widget.ocorrenciaExistente;

      // Apply [OPTIONSn] placeholder substitutions
      String texto = _textoCtrl.text.trim();
      _opcoes.forEach((placeholder, value) {
        if (value != null) texto = texto.replaceAll(placeholder, value);
      });

      if (existente == null) {
        const uuid = Uuid();
        final nova = Ocorrencia(
          id: uuid.v4(),
          numero: '',
          tipoId: _tipo!.id,
          tipoNome: _tipo!.nome,
          familiaId: _familia!.id,
          familiaNome: _familia!.nome,
          utilizadorId: _utilizadorId ?? prov.utilizadorAtual?.id ?? '',
          assunto: _assuntoCtrl.text.trim(),
          texto: texto,
          destinatarios: _destinatarios,
          cc: _cc,
          fotos: _fotos,
          localizacao: _locCtrl.text.trim().isEmpty
              ? null
              : _locCtrl.text.trim(),
          estado: EstadoOcorrencia.pendente,
          dataCriacao: now,
          dataAtualizacao: now,
          notas: _notasCtrl.text.trim().isEmpty ? null : _notasCtrl.text.trim(),
        );
        final saved = await prov.addOcorrencia(nova);
        if (enviarEmail && mounted) {
          await _lancarEmail(saved, prov);
        }
      } else {
        final updated = existente.copyWith(
          tipoId: _tipo!.id,
          tipoNome: _tipo!.nome,
          familiaId: _familia!.id,
          familiaNome: _familia!.nome,
          utilizadorId: _utilizadorId,
          assunto: _assuntoCtrl.text.trim(),
          texto: texto,
          destinatarios: _destinatarios,
          cc: _cc,
          fotos: _fotos,
          localizacao: _locCtrl.text.trim().isEmpty
              ? null
              : _locCtrl.text.trim(),
          dataAtualizacao: now,
          notas: _notasCtrl.text.trim().isEmpty ? null : _notasCtrl.text.trim(),
        );
        await prov.updateOcorrencia(updated);
        if (enviarEmail && mounted) {
          await _lancarEmail(updated, prov);
        }
      }

      if (mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _lancarEmail(Ocorrencia ocorrencia, AppProvider prov) async {
    try {
      await prov.enviarEmailOcorrencia(ocorrencia);
      if (mounted) {
        _mostrarSnack('Email enviado com sucesso!');
      }
    } catch (e) {
      if (mounted) {
        _mostrarSnack('Erro ao enviar email: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.ocorrenciaExistente == null
              ? 'Nova Ocorrência'
              : 'Editar Ocorrência',
        ),
        leading: _etapa == 1 && widget.ocorrenciaExistente == null
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() => _etapa = 0),
              )
            : null,
      ),
      body: _etapa == 0
          ? _SelecionarTipoView(onSelecionado: _selecionarTipo)
          : _DetalhesView(
              formKey: _formKey,
              tipo: _tipo,
              familia: _familia,
              assuntoCtrl: _assuntoCtrl,
              textoCtrl: _textoCtrl,
              locCtrl: _locCtrl,
              notasCtrl: _notasCtrl,
              emailToCtrl: _emailToCtrl,
              emailCcCtrl: _emailCcCtrl,
              destinatarios: _destinatarios,
              cc: _cc,
              fotos: _fotos,
              opcoes: _tipo?.opcoes ?? const [],
              opcoesValores: _opcoes,
              utilizadorId: _utilizadorId,
              onObterLoc: _obterLocalizacao,
              onAbrirMapa: _abrirMapaExterno,
              onAddFoto: _adicionarFoto,
              onRemoverFoto: _removerFoto,
              onAddDestinatario: _addDestinatario,
              onRemoverDestinatario: (e) =>
                  setState(() => _destinatarios.remove(e)),
              onAddCc: _addCc,
              onRemoverCc: (e) => setState(() => _cc.remove(e)),
              onOpcaoChanged: (ph, v) => setState(() => _opcoes[ph] = v),
            ), // <-- comma, not semicolon
      bottomNavigationBar: _etapa == 1
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _guardando ? null : () => _guardar(),
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('Guardar'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: (_guardando || !_podeEnviar)
                            ? null
                            : () => _guardar(enviarEmail: true),
                        icon: _guardando
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send),
                        label: const Text('Guardar e Enviar Email'),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }
}

// ── Selecionar Tipo ──────────────────────────────────────────────────────────

class _SelecionarTipoView extends StatefulWidget {
  final void Function(FamiliaOcorrencia, TipoOcorrencia) onSelecionado;
  const _SelecionarTipoView({required this.onSelecionado});

  @override
  State<_SelecionarTipoView> createState() => _SelecionarTipoViewState();
}

class _SelecionarTipoViewState extends State<_SelecionarTipoView> {
  FamiliaOcorrencia? _selectedFamilia;

  static const _iconMap = <String, IconData>{
    'lightbulb': Icons.lightbulb,
    'warning': Icons.warning_amber,
    'road': Icons.add_road,
    'park': Icons.park,
    'sign': Icons.signpost,
    'car': Icons.directions_car,
    'water': Icons.water_drop,
    'construction': Icons.construction,
  };

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<AppProvider>();
    final familias = prov.familias;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Step indicator
        Container(
          color: Colors.blueGrey.shade50,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              _StepCircle(number: 1, active: true),
              const SizedBox(width: 6),
              const Text(
                'Selecione a família e o tipo de ocorrência',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: familias.map((familia) {
              final tipos = prov.tiposDaFamilia(familia.id);
              final cor = Color(familia.cor);
              final expanded = _selectedFamilia?.id == familia.id;

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Column(
                  children: [
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: cor.withOpacity(0.15),
                        child: Icon(
                          _iconMap[familia.icone] ?? Icons.folder_outlined,
                          color: cor,
                        ),
                      ),
                      title: Text(
                        familia.nome,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text('${tipos.length} tipo(s)'),
                      trailing: Icon(
                        expanded ? Icons.expand_less : Icons.expand_more,
                        color: Colors.grey,
                      ),
                      onTap: () => setState(
                        () => _selectedFamilia = expanded ? null : familia,
                      ),
                    ),
                    if (expanded) ...[
                      const Divider(height: 1),
                      ...tipos.map(
                        (tipo) => ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 2,
                          ),
                          leading: Icon(
                            Icons.chevron_right,
                            color: cor,
                            size: 18,
                          ),
                          title: Text(
                            tipo.nome,
                            style: const TextStyle(fontSize: 14),
                          ),
                          onTap: () => widget.onSelecionado(familia, tipo),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _StepCircle extends StatelessWidget {
  final int number;
  final bool active;
  const _StepCircle({required this.number, required this.active});

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: 13,
      backgroundColor: active
          ? Theme.of(context).colorScheme.primary
          : Colors.grey.shade300,
      child: Text(
        '$number',
        style: TextStyle(
          fontSize: 12,
          color: active ? Colors.white : Colors.grey,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

// ── Detalhes ────────────────────────────────────────────────────────────────

class _DetalhesView extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TipoOcorrencia? tipo;
  final FamiliaOcorrencia? familia;
  final TextEditingController assuntoCtrl;
  final TextEditingController textoCtrl;
  final TextEditingController locCtrl;
  final TextEditingController notasCtrl;
  final TextEditingController emailToCtrl;
  final TextEditingController emailCcCtrl;
  final List<String> destinatarios;
  final List<String> cc;
  final List<String> fotos;
  final List<OpcaoTipo> opcoes;
  final Map<String, String?> opcoesValores;
  final String? utilizadorId;
  final VoidCallback onObterLoc;
  final VoidCallback onAbrirMapa;
  final void Function(ImageSource) onAddFoto;
  final void Function(int) onRemoverFoto;
  final VoidCallback onAddDestinatario;
  final void Function(String) onRemoverDestinatario;
  final VoidCallback onAddCc;
  final void Function(String) onRemoverCc;
  final void Function(String placeholder, String? value) onOpcaoChanged;

  const _DetalhesView({
    required this.formKey,
    required this.tipo,
    required this.familia,
    required this.assuntoCtrl,
    required this.textoCtrl,
    required this.locCtrl,
    required this.notasCtrl,
    required this.emailToCtrl,
    required this.emailCcCtrl,
    required this.destinatarios,
    required this.cc,
    required this.fotos,
    required this.opcoes,
    required this.opcoesValores,
    required this.utilizadorId,
    required this.onObterLoc,
    required this.onAbrirMapa,
    required this.onAddFoto,
    required this.onRemoverFoto,
    required this.onAddDestinatario,
    required this.onRemoverDestinatario,
    required this.onAddCc,
    required this.onRemoverCc,
    required this.onOpcaoChanged,
  });

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<AppProvider>();
    final utilizadorAtual = prov.utilizadorAtual;

    return Form(
      key: formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
        children: [
          // ── Tipo selecionado ─────────────────────────────────────────
          if (tipo != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.shade100),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 16,
                    color: Colors.blueGrey,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${familia?.nome ?? ''} › ${tipo!.nome}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.blueGrey,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),

          // ── Assunto ──────────────────────────────────────────────────
          _SectionLabel(label: 'Assunto do E-mail'),
          TextFormField(
            controller: assuntoCtrl,
            decoration: const InputDecoration(hintText: 'Assunto'),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Campo obrigatório' : null,
          ),
          const SizedBox(height: 12),

          // ── Texto ────────────────────────────────────────────────────
          _SectionLabel(label: 'Texto do E-mail'),
          TextFormField(
            controller: textoCtrl,
            minLines: 6,
            maxLines: 12,
            decoration: const InputDecoration(
              hintText: 'Texto da mensagem…',
              alignLabelWithHint: true,
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Campo obrigatório' : null,
          ),
          const SizedBox(height: 12),

          // ── Opções do template ────────────────────────────────────────
          if (opcoes.isNotEmpty)
            ...opcoes.map(
              (op) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SectionLabel(label: op.label),
                  DropdownButtonFormField<String>(
                    value: opcoesValores[op.placeholder],
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.list_alt_outlined, size: 18),
                    ),
                    hint: const Text('Selecione uma opção…'),
                    items: op.choices
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (v) => onOpcaoChanged(op.placeholder, v),
                    validator: (v) => v == null ? 'Selecione uma opção' : null,
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),

          // ── Localização ──────────────────────────────────────────────
          _SectionLabel(label: 'Localização'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  controller: locCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Morada, coordenadas ou link…',
                    prefixIcon: Icon(Icons.location_on_outlined, size: 18),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              PopupMenuButton<_LocOpcao>(
                icon: const Icon(Icons.add_location_alt),
                tooltip: 'Obter localização',
                onSelected: (opcao) async {
                  switch (opcao) {
                    case _LocOpcao.gps:
                      onObterLoc();
                    case _LocOpcao.mapa:
                      onAbrirMapa();
                    case _LocOpcao.colar:
                      final data = await Clipboard.getData(
                        Clipboard.kTextPlain,
                      );
                      final text = data?.text?.trim() ?? '';
                      if (text.isNotEmpty) locCtrl.text = text;
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: _LocOpcao.gps,
                    child: ListTile(
                      leading: Icon(Icons.my_location),
                      title: Text('Usar posição atual (GPS)'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  PopupMenuItem(
                    value: _LocOpcao.mapa,
                    child: ListTile(
                      leading: Icon(Icons.map_outlined),
                      title: Text('Abrir no mapa'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  PopupMenuItem(
                    value: _LocOpcao.colar,
                    child: ListTile(
                      leading: Icon(Icons.content_paste),
                      title: Text('Colar da área de transferência'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // ── Fotografias ──────────────────────────────────────────────
          _SectionLabel(label: 'Fotografias (${fotos.length})'),
          if (fotos.isNotEmpty)
            FotoGrid(
              fotos: fotos,
              onAdd: () => _mostrarFonteDialog(context),
              onRemove: onRemoverFoto,
            )
          else
            Row(
              children: [
                _FotoButton(
                  icon: Icons.camera_alt,
                  label: 'Câmara',
                  onTap: () => onAddFoto(ImageSource.camera),
                ),
                const SizedBox(width: 10),
                _FotoButton(
                  icon: Icons.photo_library,
                  label: 'Galeria',
                  onTap: () => onAddFoto(ImageSource.gallery),
                ),
              ],
            ),
          if (fotos.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  _FotoButton(
                    icon: Icons.camera_alt,
                    label: 'Câmara',
                    onTap: () => onAddFoto(ImageSource.camera),
                    small: true,
                  ),
                  const SizedBox(width: 8),
                  _FotoButton(
                    icon: Icons.photo_library,
                    label: 'Galeria',
                    onTap: () => onAddFoto(ImageSource.gallery),
                    small: true,
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),

          // ── Destinatários TO ─────────────────────────────────────────
          _SectionLabel(label: 'Destinatários (Para:)'),
          _EmailChipsField(
            emails: destinatarios,
            controller: emailToCtrl,
            onAdd: onAddDestinatario,
            onRemove: onRemoverDestinatario,
            hint: 'Adicionar e-mail…',
          ),
          const SizedBox(height: 12),

          // ── Destinatários CC ─────────────────────────────────────────
          _SectionLabel(label: 'Com Conhecimento (CC:)'),
          _EmailChipsField(
            emails: cc,
            controller: emailCcCtrl,
            onAdd: onAddCc,
            onRemove: onRemoverCc,
            hint: 'Adicionar e-mail CC…',
          ),
          const SizedBox(height: 12),

          // ── Utilizador ───────────────────────────────────────────────
          _SectionLabel(label: 'Utilizador'),
          InputDecorator(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.person_outline),
            ),
            child: Text(utilizadorAtual?.nome ?? '—'),
          ),
          const SizedBox(height: 12),

          // ── Notas internas ───────────────────────────────────────────
          _SectionLabel(label: 'Notas internas (opcional)'),
          TextFormField(
            controller: notasCtrl,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'Notas de acompanhamento…',
            ),
          ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  void _mostrarFonteDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Câmara'),
              onTap: () {
                Navigator.pop(context);
                onAddFoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Galeria'),
              onTap: () {
                Navigator.pop(context);
                onAddFoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }
}

enum _LocOpcao { gps, mapa, colar }

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade700,
        ),
      ),
    );
  }
}

class _FotoButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool small;

  const _FotoButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: small ? 16 : 20),
      label: Text(label, style: TextStyle(fontSize: small ? 12 : 14)),
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.symmetric(
          horizontal: small ? 10 : 14,
          vertical: small ? 6 : 10,
        ),
      ),
    );
  }
}

class _EmailChipsField extends StatelessWidget {
  final List<String> emails;
  final TextEditingController controller;
  final VoidCallback onAdd;
  final void Function(String) onRemove;
  final String hint;

  const _EmailChipsField({
    required this.emails,
    required this.controller,
    required this.onAdd,
    required this.onRemove,
    required this.hint,
  });

  void _mostrarPickerContactos(BuildContext context) async {
    final prov = context.read<AppProvider>();
    final contactos = prov.contactos;
    if (contactos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sem contactos guardados. Adicione em Configurações → Contactos.',
          ),
        ),
      );
      return;
    }
    final picked = await showModalBottomSheet<Contato>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Selecionar Contacto',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
          ),
          const Divider(height: 1),
          ...contactos.map(
            (c) => ListTile(
              leading: CircleAvatar(child: Text(c.nome[0].toUpperCase())),
              title: Text(c.nome),
              subtitle: Text(c.email),
              onTap: () => Navigator.pop(ctx, c),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
    if (picked != null) {
      controller.text = picked.email;
      onAdd();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (emails.isNotEmpty)
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: emails
                .map(
                  (e) => Chip(
                    label: Text(e, style: const TextStyle(fontSize: 12)),
                    deleteIcon: const Icon(Icons.close, size: 14),
                    onDeleted: () => onRemove(e),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: EdgeInsets.zero,
                  ),
                )
                .toList(),
          ),
        if (emails.isNotEmpty) const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(hintText: hint, isDense: true),
                onSubmitted: (_) => onAdd(),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.contacts_outlined),
              onPressed: () => _mostrarPickerContactos(context),
              tooltip: 'Selecionar contacto',
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              onPressed: onAdd,
              tooltip: 'Adicionar',
            ),
          ],
        ),
      ],
    );
  }
}
