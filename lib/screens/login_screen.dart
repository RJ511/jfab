import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/models/utilizador.dart';
import '../data/providers/app_provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  String? _selectedId;
  final _senhaCtrl = TextEditingController();
  bool _loading = false;
  String? _erro;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    // Pre-select the last logged-in user (if any).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final lastUser = context.read<AppProvider>().utilizadorAtual;
      if (lastUser != null && mounted) {
        setState(() => _selectedId = lastUser.id);
      }
    });
  }

  @override
  void dispose() {
    _senhaCtrl.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (_selectedId == null) return;
    setState(() {
      _loading = true;
      _erro = null;
    });

    final prov = context.read<AppProvider>();
    final (ok, setupRequired, errorMessage) = await prov.login(
      _selectedId!,
      _senhaCtrl.text,
    );

    if (!mounted) return;
    setState(() => _loading = false);

    if (!ok) {
      setState(() => _erro = errorMessage ?? 'Falha no login. Tente de novo.');
      return;
    }

    if (setupRequired) {
      await _promptDefinirSenha();
    }
    // AuthGate will automatically navigate to HomeScreen via notifyListeners.
  }

  Future<void> _promptDefinirSenha() async {
    final pass1Ctrl = TextEditingController();
    final pass2Ctrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var obscure1 = true;
    var obscure2 = true;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Definir palavra-passe'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Ainda não tem palavra-passe definida.\nDefina uma agora para proteger a sua conta.',
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: pass1Ctrl,
                  obscureText: obscure1,
                  decoration: InputDecoration(
                    labelText: 'Nova palavra-passe',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscure1
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () => setS(() => obscure1 = !obscure1),
                    ),
                  ),
                  validator: (v) => (v == null || v.length < 4)
                      ? 'Mínimo 4 caracteres'
                      : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: pass2Ctrl,
                  obscureText: obscure2,
                  decoration: InputDecoration(
                    labelText: 'Confirmar palavra-passe',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscure2
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () => setS(() => obscure2 = !obscure2),
                    ),
                  ),
                  validator: (v) => v != pass1Ctrl.text
                      ? 'As palavras-passe não coincidem'
                      : null,
                ),
              ],
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                await ctx.read<AppProvider>().setPasswordUtilizador(
                  _selectedId!,
                  pass1Ctrl.text,
                );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    pass1Ctrl.dispose();
    pass2Ctrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<AppProvider>();

    if (prov.carregando) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final utilizadores = prov.utilizadores.where((u) => u.ativo).toList();

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 24),
                  // ── Header ───────────────────────────────────────────────
                  const Icon(
                    Icons.location_city,
                    size: 64,
                    color: Color(0xFF1565C0),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'JFAB – Ocorrências',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Selecione o seu utilizador e introduza a palavra-passe',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                  const SizedBox(height: 28),

                  // ── User list ─────────────────────────────────────────────
                  if (utilizadores.isEmpty)
                    const Center(
                      child: Text(
                        'Sem utilizadores ativos.\nCrie um utilizador para começar.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  else
                    ...utilizadores.map(
                      (u) => _UserTile(
                        utilizador: u,
                        isSelected: _selectedId == u.id,
                        onTap: () => setState(() {
                          _selectedId = u.id;
                          _senhaCtrl.clear();
                          _erro = null;
                        }),
                      ),
                    ),

                  // ── Password field ────────────────────────────────────────
                  if (_selectedId != null) ...[
                    const SizedBox(height: 20),
                    TextField(
                      controller: _senhaCtrl,
                      obscureText: _obscure,
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: 'Palavra-passe',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                        errorText: _erro,
                      ),
                      onSubmitted: (_) => _entrar(),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _loading ? null : _entrar,
                      icon: _loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.login),
                      label: const Text('Entrar'),
                    ),
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UserTile extends StatelessWidget {
  final Utilizador utilizador;
  final bool isSelected;
  final VoidCallback onTap;

  const _UserTile({
    required this.utilizador,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: isSelected ? Theme.of(context).colorScheme.primaryContainer : null,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: isSelected ? primary : Colors.blueGrey,
          child: Text(
            utilizador.nome[0].toUpperCase(),
            style: const TextStyle(color: Colors.white),
          ),
        ),
        title: Text(
          utilizador.nome,
          style: TextStyle(
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        subtitle: Text(
          utilizador.email.isEmpty ? 'Sem e-mail' : utilizador.email,
        ),
        trailing: isSelected
            ? const Icon(Icons.check_circle, color: Colors.green)
            : null,
        onTap: onTap,
      ),
    );
  }
}
