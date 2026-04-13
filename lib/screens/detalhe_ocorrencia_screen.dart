import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/models/ocorrencia.dart';
import '../data/providers/app_provider.dart';
import '../widgets/estado_chip.dart';
import '../widgets/foto_grid.dart';
import 'nova_ocorrencia_screen.dart';

class DetalheOcorrenciaScreen extends StatefulWidget {
  final String id;

  const DetalheOcorrenciaScreen({super.key, required this.id});

  @override
  State<DetalheOcorrenciaScreen> createState() =>
      _DetalheOcorrenciaScreenState();
}

class _DetalheOcorrenciaScreenState extends State<DetalheOcorrenciaScreen> {
  @override
  Widget build(BuildContext context) {
    final prov = context.watch<AppProvider>();
    final ocorrencia = prov.ocorrencias
        .where((o) => o.id == widget.id)
        .firstOrNull;

    if (ocorrencia == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Ocorrência')),
        body: const Center(child: Text('Ocorrência não encontrada.')),
      );
    }

    final fmt = DateFormat('dd/MM/yyyy HH:mm');
    final nomeUser = prov.nomeUtilizador(ocorrencia.utilizadorId);

    return Scaffold(
      appBar: AppBar(
        title: Text(ocorrencia.numero),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Editar',
            onPressed: () => Navigator.of(context)
                .push(
                  MaterialPageRoute(
                    builder: (_) =>
                        NovaOcorrenciaScreen(ocorrenciaExistente: ocorrencia),
                  ),
                )
                .then((_) => setState(() {})),
          ),
          PopupMenuButton<String>(
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Eliminar', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
            onSelected: (v) {
              if (v == 'delete') _confirmarEliminar(context, prov);
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // ── Header ─────────────────────────────────────────────────────
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ocorrencia.numero,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.blueGrey,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              ocorrencia.assunto,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      EstadoChip(estado: ocorrencia.estado),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _InfoChip(
                        icon: Icons.folder_outlined,
                        label: ocorrencia.familiaNome,
                      ),
                      _InfoChip(
                        icon: Icons.label_outline,
                        label: ocorrencia.tipoNome,
                      ),
                      _InfoChip(icon: Icons.person_outline, label: nomeUser),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_today,
                        size: 13,
                        color: Colors.grey,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Criada: ${fmt.format(ocorrencia.dataCriacao)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                  if (ocorrencia.dataEnvio != null) ...[
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Icons.send, size: 13, color: Colors.blue),
                        const SizedBox(width: 4),
                        Text(
                          'Enviada: ${fmt.format(ocorrencia.dataEnvio!)}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.blue,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),

          // ── Ações de estado ───────────────────────────────────────────
          _EstadoAcoes(
            ocorrencia: ocorrencia,
            onEstadoChanged: (e) {
              prov.atualizarEstado(ocorrencia.id, e);
            },
          ),
          const SizedBox(height: 8),

          // ── Enviar email ──────────────────────────────────────────────
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'E-mail',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 10),
                  _EmailRow(label: 'Para:', emails: ocorrencia.destinatarios),
                  if (ocorrencia.cc.isNotEmpty)
                    _EmailRow(label: 'CC:', emails: ocorrencia.cc),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _enviarEmail(context, prov, ocorrencia),
                      icon: const Icon(Icons.send),
                      label: const Text('Enviar / Reenviar E-mail'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),

          // ── Texto ────────────────────────────────────────────────────
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Texto da Mensagem',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    ocorrencia.texto,
                    style: const TextStyle(fontSize: 13, height: 1.5),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),

          // ── Localização ───────────────────────────────────────────────
          if (ocorrencia.localizacao != null &&
              ocorrencia.localizacao!.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Localização',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            ocorrencia.localizacao!,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () => _abrirMapa(ocorrencia.localizacao!),
                          icon: const Icon(Icons.map_outlined, size: 16),
                          label: const Text(
                            'Ver no Maps',
                            style: TextStyle(fontSize: 12),
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          if (ocorrencia.localizacao != null &&
              ocorrencia.localizacao!.isNotEmpty)
            const SizedBox(height: 8),

          // ── Fotografias ───────────────────────────────────────────────
          if (ocorrencia.fotos.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Fotografias (${ocorrencia.fotos.length})',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FotoGrid(fotos: ocorrencia.fotos, readOnly: true),
                  ],
                ),
              ),
            ),
          if (ocorrencia.fotos.isNotEmpty) const SizedBox(height: 8),

          // ── Notas ────────────────────────────────────────────────────
          if (ocorrencia.notas != null && ocorrencia.notas!.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Notas Internas',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      ocorrencia.notas!,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.blueGrey,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Future<void> _enviarEmail(
    BuildContext context,
    AppProvider prov,
    Ocorrencia ocorrencia,
  ) async {
    try {
      await prov.enviarEmailOcorrencia(ocorrencia);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Email enviado com sucesso!')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Erro ao enviar email: $e')));
      }
    }
  }

  Future<void> _abrirMapa(String localizacao) async {
    final text = localizacao.trim();

    // Prefer any http/https URL embedded in the text (e.g. maps.google.com link).
    final urlMatch = RegExp(r'https?://\S+').firstMatch(text);
    if (urlMatch != null) {
      final uri = Uri.tryParse(urlMatch.group(0)!);
      if (uri != null && await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    }

    // Fall back: look for bare "lat, lon" anywhere in the text.
    final coordsMatch = RegExp(
      r'(-?\d+\.?\d*)\s*,\s*(-?\d+\.?\d*)',
    ).firstMatch(text);
    if (coordsMatch != null) {
      final lat = coordsMatch.group(1)!;
      final lon = coordsMatch.group(2)!;
      final uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=$lat,$lon',
      );
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    }

    // Last resort: text search on Google Maps.
    final encoded = Uri.encodeComponent(text.split('\n').first);
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$encoded',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _confirmarEliminar(
    BuildContext context,
    AppProvider prov,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar ocorrência'),
        content: const Text(
          'Tem a certeza que deseja eliminar esta ocorrência?',
        ),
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
    if (confirm == true) {
      await prov.deleteOcorrencia(widget.id);
      if (context.mounted) Navigator.of(context).pop();
    }
  }
}

// ── Supporting widgets ────────────────────────────────────────────────────────

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.blueGrey.shade50,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.blueGrey),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Colors.blueGrey),
          ),
        ],
      ),
    );
  }
}

class _EmailRow extends StatelessWidget {
  final String label;
  final List<String> emails;
  const _EmailRow({required this.label, required this.emails});

  @override
  Widget build(BuildContext context) {
    if (emails.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 36,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Colors.blueGrey,
              ),
            ),
          ),
          Expanded(
            child: Wrap(
              spacing: 4,
              runSpacing: 2,
              children: emails
                  .map(
                    (e) => Text(
                      e,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.blueGrey,
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _EstadoAcoes extends StatelessWidget {
  final Ocorrencia ocorrencia;
  final void Function(EstadoOcorrencia) onEstadoChanged;

  const _EstadoAcoes({required this.ocorrencia, required this.onEstadoChanged});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Estado',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: EstadoOcorrencia.values.map((e) {
                final selected = ocorrencia.estado == e;
                return FilterChip(
                  label: Text(e.label, style: const TextStyle(fontSize: 12)),
                  selected: selected,
                  onSelected: selected ? null : (_) => onEstadoChanged(e),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
