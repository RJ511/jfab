import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/models/familia_ocorrencia.dart';
import '../data/models/ocorrencia.dart';
import '../data/models/tipo_ocorrencia.dart';
import '../data/models/utilizador.dart';
import '../data/providers/app_provider.dart';
import '../widgets/estado_chip.dart';
import 'detalhe_ocorrencia_screen.dart';

class ListaOcorrenciasScreen extends StatefulWidget {
  final EstadoOcorrencia? initialEstado;
  final String? initialUtilizadorId;
  final String? initialFamiliaId;
  final String? initialTipoId;
  final String? initialQuery;

  /// When set, the screen opens directly on the list view (etapa 1) and
  /// this label is shown in the AppBar instead of 'Ocorrências'.
  final String? titulo;

  const ListaOcorrenciasScreen({
    super.key,
    this.initialEstado,
    this.initialUtilizadorId,
    this.initialFamiliaId,
    this.initialTipoId,
    this.initialQuery,
    this.titulo,
  });

  @override
  State<ListaOcorrenciasScreen> createState() => _ListaOcorrenciasScreenState();
}

class _ListaOcorrenciasScreenState extends State<ListaOcorrenciasScreen> {
  int _etapa = 0; // 0 = selecionar família/tipo, 1 = listar ocorrências
  EstadoOcorrencia? _filtroEstado;
  String? _filtroFamiliaId;
  String? _filtroTipoId;
  String _query = '';
  bool _filtrosExpandidos = false;

  /// null = todos; especial valor _meuId = apenas do utilizador atual.
  String? _filtroUtilizadorId;
  final _searchCtrl = TextEditingController();

  static const String _meuId = '__meu__';

  @override
  void initState() {
    super.initState();
    _filtroEstado = widget.initialEstado;
    _filtroUtilizadorId = widget.initialUtilizadorId;
    _filtroFamiliaId = widget.initialFamiliaId;
    _filtroTipoId = widget.initialTipoId;
    _query = widget.initialQuery ?? '';
    _searchCtrl.text = _query;

    if (widget.initialFamiliaId != null || widget.initialTipoId != null) {
      _etapa = 1;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<AppProvider>();
    final familias = prov.familias;
    final tipos = prov.tipos;

    final tiposFiltrados = _filtroFamiliaId == null
        ? tipos
        : tipos.where((t) => t.familiaId == _filtroFamiliaId).toList();

    final resolvedUserId = _filtroUtilizadorId == _meuId
        ? prov.utilizadorAtual?.id
        : _filtroUtilizadorId;

    final lista = prov.ocorrenciasFiltradas(
      utilizadorId: resolvedUserId,
      estado: _filtroEstado,
      familiaId: _filtroFamiliaId,
      tipoId: _filtroTipoId,
      query: _query.isEmpty ? null : _query,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _etapa == 0 ? (widget.titulo ?? 'Selecionar Tipo') : 'Ocorrências',
        ),
        leading: _etapa == 1
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => setState(() => _etapa = 0),
              )
            : null,
      ),
      body: _etapa == 0
          ? _SelecionarTipoListaView(
              filtroEstado: _filtroEstado,
              filtroUtilizadorId: _filtroUtilizadorId == _meuId
                  ? context.read<AppProvider>().utilizadorAtual?.id
                  : _filtroUtilizadorId,
              onSelecionado: (familia, tipo) {
                setState(() {
                  _filtroFamiliaId = familia.id;
                  _filtroTipoId = tipo.id;
                  _etapa = 1;
                });
              },
            )
          : Column(
              children: [
                Container(
                  color: Colors.blueGrey.shade50,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  child: Column(
                    children: [
                      TextField(
                        controller: _searchCtrl,
                        decoration: InputDecoration(
                          hintText:
                              'Pesquisar por n.º, assunto, família, tipo... ',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          suffixIcon: _query.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _query = '');
                                  },
                                )
                              : null,
                          isDense: true,
                          fillColor: Colors.white,
                          filled: true,
                        ),
                        onChanged: (v) => setState(() => _query = v),
                      ),
                      Row(
                        children: [
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () => setState(
                              () => _filtrosExpandidos = !_filtrosExpandidos,
                            ),
                            icon: Icon(
                              _filtrosExpandidos
                                  ? Icons.filter_list_off
                                  : Icons.filter_list,
                              size: 18,
                            ),
                            label: Text(
                              _filtrosExpandidos ? 'Ocultar filtros' : 'Filtros',
                            ),
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                          ),
                        ],
                      ),
                      if (_filtrosExpandidos) ...[                        
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: _UtilizadorDropdown(
                                utilizadores: prov.utilizadores,
                                selectedId: _filtroUtilizadorId,
                                meId: prov.utilizadorAtual?.id,
                                meuPlaceholder: _meuId,
                                onChanged: (v) =>
                                    setState(() => _filtroUtilizadorId = v),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _EstadoDropdown(
                                estado: _filtroEstado,
                                onChanged: (v) =>
                                    setState(() => _filtroEstado = v),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _FamiliaDropdown(
                                familias: familias,
                                familiaId: _filtroFamiliaId,
                                onChanged: (id) {
                                  setState(() {
                                    _filtroFamiliaId = id;
                                    final tiposDaFamilia = id == null
                                        ? tipos
                                        : tipos
                                              .where((t) => t.familiaId == id)
                                              .toList();
                                    if (_filtroTipoId != null &&
                                        !tiposDaFamilia.any(
                                          (t) => t.id == _filtroTipoId,
                                        )) {
                                      _filtroTipoId = null;
                                    }
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _TipoDropdown(
                                tipos: tiposFiltrados,
                                tipoId: _filtroTipoId,
                                onChanged: (id) =>
                                    setState(() => _filtroTipoId = id),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                // ── Lista ────────────────────────────────────────────────
                Expanded(
                  child: prov.carregando
                      ? const Center(child: CircularProgressIndicator())
                      : lista.isEmpty
                      ? const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.inbox_outlined,
                                size: 64,
                                color: Colors.grey,
                              ),
                              SizedBox(height: 12),
                              Text(
                                'Sem resultados',
                                style: TextStyle(color: Colors.grey),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: prov.recarregar,
                          child: ListView.builder(
                            padding: const EdgeInsets.only(bottom: 100),
                            itemCount: lista.length,
                            itemBuilder: (context, index) =>
                                _OcorrenciaListItem(ocorrencia: lista[index]),
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}

class _SelecionarTipoListaView extends StatefulWidget {
  final void Function(FamiliaOcorrencia, TipoOcorrencia) onSelecionado;
  final EstadoOcorrencia? filtroEstado;
  final String? filtroUtilizadorId;

  const _SelecionarTipoListaView({
    required this.onSelecionado,
    this.filtroEstado,
    this.filtroUtilizadorId,
  });

  @override
  State<_SelecionarTipoListaView> createState() =>
      _SelecionarTipoListaViewState();
}

class _SelecionarTipoListaViewState extends State<_SelecionarTipoListaView> {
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
    // Filter occurrences by the active estado/utilizador so counts match.
    final ocorrencias = prov.ocorrenciasFiltradas(
      estado: widget.filtroEstado,
      utilizadorId: widget.filtroUtilizadorId,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          color: Colors.blueGrey.shade50,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              const _StepCircle(number: 1, active: true),
              const SizedBox(width: 6),
              const Text(
                'Selecione a família e o tipo de ocorrência',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: familias.map((familia) {
              final tipos = prov.tiposDaFamilia(familia.id);
              final familiaCount = ocorrencias
                  .where((o) => o.familiaId == familia.id)
                  .length;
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
                      subtitle: Text(
                        '${tipos.length} tipo(s) · $familiaCount ocorrência(s)',
                      ),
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
                      ...tipos.map((tipo) {
                        final tipoCount = ocorrencias
                            .where((o) => o.tipoId == tipo.id)
                            .length;
                        return ListTile(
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
                            '${tipo.nome} [$tipoCount]',
                            style: const TextStyle(fontSize: 14),
                          ),
                          onTap: () => widget.onSelecionado(familia, tipo),
                        );
                      }),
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

class _OcorrenciaListItem extends StatelessWidget {
  final Ocorrencia ocorrencia;

  const _OcorrenciaListItem({required this.ocorrencia});

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd/MM/yy');
    final prov = context.read<AppProvider>();

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => DetalheOcorrenciaScreen(id: ocorrencia.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Icon
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.blueGrey.shade50,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.report_outlined,
                  color: Colors.blueGrey,
                ),
              ),
              const SizedBox(width: 10),
              // Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          ocorrencia.numero,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.blueGrey,
                          ),
                        ),
                        const Spacer(),
                        EstadoChip(estado: ocorrencia.estado, small: true),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ocorrencia.assunto,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${ocorrencia.familiaNome} · ${ocorrencia.tipoNome}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.blueGrey,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.person_outline,
                          size: 12,
                          color: Colors.grey.shade500,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          prov.nomeUtilizador(ocorrencia.utilizadorId),
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          fmt.format(ocorrencia.dataCriacao),
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                          ),
                        ),
                        if (ocorrencia.fotos.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.photo_library_outlined,
                            size: 13,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            '${ocorrencia.fotos.length}',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade400,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Filtros ─────────────────────────────────────────────────────────────────

class _UtilizadorDropdown extends StatelessWidget {
  final List<Utilizador> utilizadores;
  final String? selectedId;
  final String? meId;
  final String meuPlaceholder;
  final ValueChanged<String?> onChanged;

  const _UtilizadorDropdown({
    required this.utilizadores,
    required this.selectedId,
    required this.meId,
    required this.meuPlaceholder,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String?>(
      initialValue: selectedId,
      decoration: const InputDecoration(
        labelText: 'Utilizador',
        prefixIcon: Icon(Icons.person_outline, size: 18),
        isDense: true,
      ),
      items: [
        const DropdownMenuItem<String?>(value: null, child: Text('Todos')),
        if (meId != null)
          DropdownMenuItem<String?>(
            value: meuPlaceholder,
            child: const Text('Minhas'),
          ),
        ...utilizadores.map(
          (u) => DropdownMenuItem<String?>(value: u.id, child: Text(u.nome)),
        ),
      ],
      onChanged: onChanged,
    );
  }
}

class _EstadoDropdown extends StatelessWidget {
  final EstadoOcorrencia? estado;
  final ValueChanged<EstadoOcorrencia?> onChanged;

  const _EstadoDropdown({required this.estado, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<EstadoOcorrencia?>(
      initialValue: estado,
      decoration: const InputDecoration(
        labelText: 'Estado',
        prefixIcon: Icon(Icons.tune, size: 18),
        isDense: true,
      ),
      items: [
        const DropdownMenuItem<EstadoOcorrencia?>(
          value: null,
          child: Text('Todos os estados'),
        ),
        ...EstadoOcorrencia.values.map(
          (e) => DropdownMenuItem<EstadoOcorrencia?>(
            value: e,
            child: Text(e.label),
          ),
        ),
      ],
      onChanged: onChanged,
    );
  }
}

class _FamiliaDropdown extends StatelessWidget {
  final List<FamiliaOcorrencia> familias;
  final String? familiaId;
  final ValueChanged<String?> onChanged;

  const _FamiliaDropdown({
    required this.familias,
    required this.familiaId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String?>(
      initialValue: familiaId,
      decoration: const InputDecoration(
        labelText: 'Família',
        prefixIcon: Icon(Icons.category_outlined, size: 18),
        isDense: true,
      ),
      items: [
        const DropdownMenuItem<String?>(value: null, child: Text('Todas')),
        ...familias.map(
          (f) => DropdownMenuItem<String?>(value: f.id, child: Text(f.nome)),
        ),
      ],
      onChanged: onChanged,
    );
  }
}

class _TipoDropdown extends StatelessWidget {
  final List<TipoOcorrencia> tipos;
  final String? tipoId;
  final ValueChanged<String?> onChanged;

  const _TipoDropdown({
    required this.tipos,
    required this.tipoId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String?>(
      initialValue: tipoId,
      decoration: const InputDecoration(
        labelText: 'Tipo',
        prefixIcon: Icon(Icons.label_outline, size: 18),
        isDense: true,
      ),
      items: [
        const DropdownMenuItem<String?>(value: null, child: Text('Todos')),
        ...tipos.map(
          (t) => DropdownMenuItem<String?>(value: t.id, child: Text(t.nome)),
        ),
      ],
      onChanged: onChanged,
    );
  }
}
