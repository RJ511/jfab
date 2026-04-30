import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../data/models/familia_ocorrencia.dart';
import '../data/models/tipo_ocorrencia.dart';
import '../data/providers/app_provider.dart';

class FamiliasTiposScreen extends StatelessWidget {
  const FamiliasTiposScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Famílias e Tipos')),
      body: _FamiliasTiposList(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editarFamilia(context, null),
        icon: const Icon(Icons.add),
        label: const Text('Nova Família'),
      ),
    );
  }

  Future<void> _editarFamilia(
    BuildContext context,
    FamiliaOcorrencia? existing,
  ) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FamiliaForm(existing: existing),
    );
  }
}

class _FamiliasTiposList extends StatelessWidget {
  static const _iconMap = <String, IconData>{
    'lightbulb': Icons.lightbulb,
    'warning': Icons.warning_amber,
    'road': Icons.add_road,
    'park': Icons.park,
    'sign': Icons.signpost,
    'car': Icons.directions_car,
    'water': Icons.water_drop,
    'construction': Icons.construction,
    'folder': Icons.folder_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<AppProvider>();
    final familias = prov.familias;

    if (familias.isEmpty) {
      return const Center(child: Text('Sem famílias configuradas.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
      itemCount: familias.length,
      itemBuilder: (context, fIdx) {
        final familia = familias[fIdx];
        final tipos = prov.tiposDaFamilia(familia.id);
        final cor = Color(familia.cor);

        return Card(
          child: ExpansionTile(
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
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  onPressed: () => _editarFamiliaAction(context, familia),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: Colors.red,
                  ),
                  onPressed: () => _eliminarFamilia(context, prov, familia),
                ),
                const Icon(Icons.expand_more),
              ],
            ),
            children: [
              ...tipos.map(
                (tipo) => ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
                  leading: Icon(Icons.chevron_right, color: cor, size: 18),
                  title: Text(tipo.nome, style: const TextStyle(fontSize: 13)),
                  subtitle: Text(
                    tipo.assuntoEmail,
                    style: const TextStyle(fontSize: 11),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        onPressed: () => _editarTipo(context, familia, tipo),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 16,
                          color: Colors.red,
                        ),
                        onPressed: () => _eliminarTipo(context, prov, tipo),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: OutlinedButton.icon(
                  onPressed: () => _editarTipo(context, familia, null),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text(
                    'Novo Tipo',
                    style: TextStyle(fontSize: 13),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _editarFamiliaAction(
    BuildContext context,
    FamiliaOcorrencia familia,
  ) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _FamiliaForm(existing: familia),
    );
  }

  Future<void> _editarTipo(
    BuildContext context,
    FamiliaOcorrencia familia,
    TipoOcorrencia? existing,
  ) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _TipoForm(familia: familia, existing: existing),
    );
  }

  Future<void> _eliminarFamilia(
    BuildContext context,
    AppProvider prov,
    FamiliaOcorrencia familia,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar família'),
        content: Text('Eliminar "${familia.nome}" e todos os seus tipos?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirm == true) await prov.deleteFamilia(familia.id);
  }

  Future<void> _eliminarTipo(
    BuildContext context,
    AppProvider prov,
    TipoOcorrencia tipo,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar tipo'),
        content: Text('Eliminar "${tipo.nome}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirm == true) await prov.deleteTipo(tipo.id);
  }
}

// ── Família Form ─────────────────────────────────────────────────────────────

class _FamiliaForm extends StatefulWidget {
  final FamiliaOcorrencia? existing;
  const _FamiliaForm({this.existing});

  @override
  State<_FamiliaForm> createState() => _FamiliaFormState();
}

class _FamiliaFormState extends State<_FamiliaForm> {
  final _nomeCtrl = TextEditingController();
  String _icone = 'folder';
  int _cor = 0xFF607D8B;

  static const _icones = [
    'lightbulb',
    'warning',
    'road',
    'park',
    'car',
    'water',
    'construction',
    'folder',
  ];
  static const _cores = [
    0xFFFF8F00,
    0xFFE65100,
    0xFF546E7A,
    0xFF2E7D32,
    0xFF1565C0,
    0xFF6A1B9A,
    0xFF607D8B,
    0xFFD32F2F,
  ];

  static const _iconMap = <String, IconData>{
    'lightbulb': Icons.lightbulb,
    'warning': Icons.warning_amber,
    'road': Icons.add_road,
    'park': Icons.park,
    'sign': Icons.signpost,
    'car': Icons.directions_car,
    'water': Icons.water_drop,
    'construction': Icons.construction,
    'folder': Icons.folder_outlined,
  };

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) {
      _nomeCtrl.text = widget.existing!.nome;
      _icone = widget.existing!.icone;
      _cor = widget.existing!.cor;
    }
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_nomeCtrl.text.trim().isEmpty) return;
    final prov = context.read<AppProvider>();
    if (widget.existing == null) {
      final nova = FamiliaOcorrencia(
        id: const Uuid().v4(),
        nome: _nomeCtrl.text.trim(),
        icone: _icone,
        cor: _cor,
        ordem: prov.familias.length + 1,
      );
      await prov.addFamilia(nova);
    } else {
      await prov.updateFamilia(
        widget.existing!.copyWith(
          nome: _nomeCtrl.text.trim(),
          icone: _icone,
          cor: _cor,
        ),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.existing == null ? 'Nova Família' : 'Editar Família',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nomeCtrl,
              decoration: const InputDecoration(labelText: 'Nome da família'),
              autofocus: true,
            ),
            const SizedBox(height: 12),
            const Text('Ícone', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: _icones
                  .map(
                    (ic) => GestureDetector(
                      onTap: () => setState(() => _icone = ic),
                      child: CircleAvatar(
                        backgroundColor: _icone == ic
                            ? Theme.of(context).colorScheme.primary
                            : Colors.grey.shade200,
                        child: Icon(
                          _iconMap[ic] ?? Icons.folder_outlined,
                          color: _icone == ic ? Colors.white : Colors.grey,
                          size: 20,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            const Text('Cor', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: _cores
                  .map(
                    (c) => GestureDetector(
                      onTap: () => setState(() => _cor = c),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: _cor == c
                              ? Border.all(color: Colors.black54, width: 2.5)
                              : null,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _guardar,
                child: const Text('Guardar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Tipo Form ────────────────────────────────────────────────────────────────

class _TipoForm extends StatefulWidget {
  final FamiliaOcorrencia familia;
  final TipoOcorrencia? existing;
  const _TipoForm({required this.familia, this.existing});

  @override
  State<_TipoForm> createState() => _TipoFormState();
}

class _TipoFormState extends State<_TipoForm> {
  final _nomeCtrl = TextEditingController();
  final _assuntoCtrl = TextEditingController();
  final _textoCtrl = TextEditingController();
  final _desCtrl = TextEditingController();
  final _ccCtrl = TextEditingController();
  List<String> _destinatarios = [];
  List<String> _cc = [];

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) {
      final e = widget.existing!;
      _nomeCtrl.text = e.nome;
      _assuntoCtrl.text = e.assuntoEmail;
      _textoCtrl.text = e.textoEmail;
      _destinatarios = List.from(e.destinatariosDefault);
      _cc = List.from(e.ccDefault);
    }
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _assuntoCtrl.dispose();
    _textoCtrl.dispose();
    _desCtrl.dispose();
    _ccCtrl.dispose();
    super.dispose();
  }

  bool _validarEmail(String email) {
    final re = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
    return re.hasMatch(email);
  }

  void _flushPendingEmail(TextEditingController ctrl, List<String> list) {
    final v = ctrl.text.trim();
    if (v.isNotEmpty && _validarEmail(v) && !list.contains(v)) {
      list.add(v);
      ctrl.clear();
    }
  }

  Future<void> _guardar() async {
    if (_nomeCtrl.text.trim().isEmpty || _assuntoCtrl.text.trim().isEmpty) {
      return;
    }
    // Flush any email typed in the chips fields but not yet added via the + button.
    _flushPendingEmail(_desCtrl, _destinatarios);
    _flushPendingEmail(_ccCtrl, _cc);

    final prov = context.read<AppProvider>();
    if (widget.existing == null) {
      final novo = TipoOcorrencia(
        id: const Uuid().v4(),
        familiaId: widget.familia.id,
        nome: _nomeCtrl.text.trim(),
        assuntoEmail: _assuntoCtrl.text.trim(),
        textoEmail: _textoCtrl.text.trim(),
        destinatariosDefault: _destinatarios,
        ccDefault: _cc,
      );
      await prov.addTipo(novo);
    } else {
      await prov.updateTipo(
        widget.existing!.copyWith(
          nome: _nomeCtrl.text.trim(),
          assuntoEmail: _assuntoCtrl.text.trim(),
          textoEmail: _textoCtrl.text.trim(),
          destinatariosDefault: _destinatarios,
          ccDefault: _cc,
        ),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.existing == null
                  ? 'Novo Tipo – ${widget.familia.nome}'
                  : 'Editar Tipo',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nomeCtrl,
              decoration: const InputDecoration(labelText: 'Nome do tipo'),
              autofocus: true,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _assuntoCtrl,
              decoration: const InputDecoration(
                labelText: 'Assunto padrão do e-mail',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _textoCtrl,
              decoration: const InputDecoration(
                labelText: 'Texto padrão do e-mail',
                alignLabelWithHint: true,
              ),
              minLines: 4,
              maxLines: 8,
            ),
            const SizedBox(height: 10),
            _ChipsInput(
              label: 'Destinatários padrão (Para:)',
              items: _destinatarios,
              controller: _desCtrl,
              onAdd: () {
                final v = _desCtrl.text.trim();
                if (v.isNotEmpty &&
                    _validarEmail(v) &&
                    !_destinatarios.contains(v)) {
                  setState(() {
                    _destinatarios.add(v);
                    _desCtrl.clear();
                  });
                }
              },
              onRemove: (e) => setState(() => _destinatarios.remove(e)),
            ),
            const SizedBox(height: 10),
            _ChipsInput(
              label: 'CC padrão',
              items: _cc,
              controller: _ccCtrl,
              onAdd: () {
                final v = _ccCtrl.text.trim();
                if (v.isNotEmpty && _validarEmail(v) && !_cc.contains(v)) {
                  setState(() {
                    _cc.add(v);
                    _ccCtrl.clear();
                  });
                }
              },
              onRemove: (e) => setState(() => _cc.remove(e)),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _guardar,
                child: const Text('Guardar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChipsInput extends StatelessWidget {
  final String label;
  final List<String> items;
  final TextEditingController controller;
  final VoidCallback onAdd;
  final void Function(String) onRemove;

  const _ChipsInput({
    required this.label,
    required this.items,
    required this.controller,
    required this.onAdd,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
        ),
        const SizedBox(height: 4),
        if (items.isNotEmpty)
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: items
                .map(
                  (e) => Chip(
                    label: Text(e, style: const TextStyle(fontSize: 12)),
                    onDeleted: () => onRemove(e),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                )
                .toList(),
          ),
        if (items.isNotEmpty) const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  hintText: 'email@exemplo.pt',
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
                onSubmitted: (_) => onAdd(),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              onPressed: onAdd,
            ),
          ],
        ),
      ],
    );
  }
}
