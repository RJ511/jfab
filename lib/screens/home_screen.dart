import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/models/ocorrencia.dart';
import '../data/providers/app_provider.dart';
import '../widgets/estado_chip.dart';
import 'lista_ocorrencias_screen.dart';
import 'nova_ocorrencia_screen.dart';
import 'detalhe_ocorrencia_screen.dart';
import 'configuracoes_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _navIdx = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _navIdx,
        children: const [
          _DashboardTab(),
          ListaOcorrenciasScreen(),
          ConfiguracoesScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIdx,
        onDestinationSelected: (i) => setState(() => _navIdx = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Início',
          ),
          NavigationDestination(
            icon: Icon(Icons.list_alt_outlined),
            selectedIcon: Icon(Icons.list_alt),
            label: 'Ocorrências',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Configurações',
          ),
        ],
      ),
      floatingActionButton: _navIdx != 2
          ? FloatingActionButton.extended(
              onPressed: () => _novaOcorrencia(context),
              icon: const Icon(Icons.add),
              label: const Text('Nova Ocorrência'),
            )
          : null,
    );
  }

  Future<void> _novaOcorrencia(BuildContext context) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const NovaOcorrenciaScreen()));
  }
}

// ── Dashboard Tab ────────────────────────────────────────────────────────────

class _DashboardTab extends StatelessWidget {
  const _DashboardTab();

  Future<void> _abrirListaOcorrencias(
    BuildContext context, {
    EstadoOcorrencia? estado,
    String titulo = 'Total',
  }) async {
    final userId = context.read<AppProvider>().utilizadorAtual?.id;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ListaOcorrenciasScreen(
          initialEstado: estado,
          initialUtilizadorId: userId,
          titulo: titulo,
        ),
      ),
    );
  }

  Future<void> _confirmarLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Terminar sessão'),
        content: const Text('Tem a certeza que quer terminar a sessão?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Terminar sessão'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<AppProvider>().logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<AppProvider>();

    if (prov.carregando) {
      return const Center(child: CircularProgressIndicator());
    }

    if (prov.erro != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 56, color: Colors.red),
              const SizedBox(height: 16),
              const Text(
                'Erro ao carregar base de dados',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: SelectableText(
                  prov.erro!,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => context.read<AppProvider>().inicializar(),
                icon: const Icon(Icons.refresh),
                label: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      );
    }

    final user = prov.utilizadorAtual;
    // Dashboard always shows only the logged-in user's occurrences.
    final minhas = prov.ocorrenciasFiltradas(utilizadorId: user?.id);
    final recentes = minhas.take(8).toList();

    final counts = <EstadoOcorrencia, int>{};
    for (final o in minhas) {
      counts[o.estado] = (counts[o.estado] ?? 0) + 1;
    }

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          expandedHeight: 120,
          floating: false,
          pinned: true,
          flexibleSpace: FlexibleSpaceBar(
            title: const Text(
              'JFAB – Ocorrências',
              style: TextStyle(fontSize: 16, color: Colors.white),
            ),
            background: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF1565C0), Color(0xFF1976D2)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),
          actions: [
            if (user != null)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Center(
                  child: Chip(
                    avatar: CircleAvatar(
                      backgroundColor: Colors.white24,
                      child: Text(
                        user.nome[0].toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    label: Text(
                      user.nome,
                      style: const TextStyle(color: Colors.blue, fontSize: 12),
                    ),
                    backgroundColor: Colors.white12,
                    side: BorderSide.none,
                  ),
                ),
              ),
            IconButton(
              icon: const Icon(Icons.logout, color: Colors.white),
              tooltip: 'Terminar sessão',
              onPressed: () => _confirmarLogout(context),
            ),
          ],
        ),
        SliverPadding(
          padding: const EdgeInsets.all(12),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              // ── Stats ──────────────────────────────────────────────────
              Text(
                'As minhas ocorrências',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              _StatsGrid(
                counts: counts,
                total: minhas.length,
                onTapTotal: () =>
                    _abrirListaOcorrencias(context, titulo: 'Total'),
                onTapEstado: (estado) => _abrirListaOcorrencias(
                  context,
                  estado: estado,
                  titulo: estado.label,
                ),
              ),
              const SizedBox(height: 20),
              // ── Recentes ──────────────────────────────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Recentes',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (minhas.length > 8)
                    TextButton(
                      onPressed: () => _abrirListaOcorrencias(context),
                      child: const Text('Ver todas'),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              if (recentes.isEmpty)
                const _EmptyCard()
              else
                ...recentes.map((o) => _OcorrenciaCard(ocorrencia: o)),
              const SizedBox(height: 80),
            ]),
          ),
        ),
      ],
    );
  }
}

class _StatsGrid extends StatelessWidget {
  final Map<EstadoOcorrencia, int> counts;
  final int total;
  final VoidCallback onTapTotal;
  final ValueChanged<EstadoOcorrencia> onTapEstado;

  const _StatsGrid({
    required this.counts,
    required this.total,
    required this.onTapTotal,
    required this.onTapEstado,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 8,
      mainAxisSpacing: 8,
      childAspectRatio: 1.2,
      children: [
        _StatCard(
          label: 'Total',
          value: total,
          color: Colors.blueGrey,
          icon: Icons.folder_copy,
          onTap: onTapTotal,
        ),
        _StatCard(
          label: 'Pendentes',
          value: counts[EstadoOcorrencia.pendente] ?? 0,
          color: Colors.orange,
          icon: Icons.schedule,
          onTap: () => onTapEstado(EstadoOcorrencia.pendente),
        ),
        _StatCard(
          label: 'Enviadas',
          value: counts[EstadoOcorrencia.enviada] ?? 0,
          color: Colors.blue,
          icon: Icons.send,
          onTap: () => onTapEstado(EstadoOcorrencia.enviada),
        ),
        _StatCard(
          label: 'Em Curso',
          value: counts[EstadoOcorrencia.emProgresso] ?? 0,
          color: Colors.purple,
          icon: Icons.engineering,
          onTap: () => onTapEstado(EstadoOcorrencia.emProgresso),
        ),
        _StatCard(
          label: 'Resolvidas',
          value: counts[EstadoOcorrencia.resolvida] ?? 0,
          color: Colors.green,
          icon: Icons.check_circle,
          onTap: () => onTapEstado(EstadoOcorrencia.resolvida),
        ),
        _StatCard(
          label: 'Fechadas',
          value: counts[EstadoOcorrencia.fechada] ?? 0,
          color: Colors.grey,
          icon: Icons.archive,
          onTap: () => onTapEstado(EstadoOcorrencia.fechada),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  final IconData icon;
  final VoidCallback? onTap;

  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 4),
              Text(
                value.toString(),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              Text(
                label,
                style: const TextStyle(fontSize: 10, color: Colors.black54),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(Icons.inbox_outlined, size: 48, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            const Text(
              'Sem ocorrências registadas',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 4),
            const Text(
              'Toque no botão + para criar uma',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}

class _OcorrenciaCard extends StatelessWidget {
  final Ocorrencia ocorrencia;

  const _OcorrenciaCard({required this.ocorrencia});

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd/MM/yyyy HH:mm');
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    ocorrencia.numero,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.blueGrey,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      ocorrencia.familiaNome,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.blueGrey,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  EstadoChip(estado: ocorrencia.estado, small: true),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                ocorrencia.assunto,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (ocorrencia.localizacao != null &&
                  ocorrencia.localizacao!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Row(
                  children: [
                    const Icon(Icons.location_on, size: 12, color: Colors.grey),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        ocorrencia.localizacao!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.read<AppProvider>().nomeUtilizador(
                      ocorrencia.utilizadorId,
                    ),
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                  Text(
                    fmt.format(ocorrencia.dataCriacao),
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
