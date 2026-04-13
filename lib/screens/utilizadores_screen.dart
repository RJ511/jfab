import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../data/models/utilizador.dart';
import '../data/providers/app_provider.dart';

class UtilizadoresScreen extends StatelessWidget {
  const UtilizadoresScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<AppProvider>();
    final utilizadores = prov.utilizadores;

    return Scaffold(
      appBar: AppBar(title: const Text('Utilizadores')),
      body: utilizadores.isEmpty
          ? const Center(child: Text('Sem utilizadores.'))
          : ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              itemCount: utilizadores.length,
              itemBuilder: (context, index) {
                final u = utilizadores[index];
                final isAtual = prov.utilizadorAtual?.id == u.id;
                return Card(
                  child: ListTile(
                    leading: Stack(
                      children: [
                        CircleAvatar(
                          backgroundColor: u.ativo
                              ? Theme.of(context).colorScheme.primary
                              : Colors.grey,
                          child: Text(
                            u.nome[0].toUpperCase(),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        if (isAtual)
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: Colors.green,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    title: Row(
                      children: [
                        Text(u.nome),
                        if (isAtual) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.green.shade300),
                            ),
                            child: const Text(
                              'Sessão ativa',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.green,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                        if (!u.temSenha) ...[
                          const SizedBox(width: 6),
                          Tooltip(
                            message: 'Sem palavra-passe definida',
                            child: Icon(
                              Icons.lock_open_outlined,
                              size: 14,
                              color: Colors.orange.shade700,
                            ),
                          ),
                        ],
                      ],
                    ),
                    subtitle: Text(u.email.isEmpty ? 'Sem e-mail' : u.email),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: u.ativo,
                          onChanged: (v) async {
                            await prov.updateUtilizador(u.copyWith(ativo: v));
                          },
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () => _editarUtilizador(context, u),
                        ),
                        if (!isAtual)
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: Colors.red,
                            ),
                            onPressed: () =>
                                _eliminarUtilizador(context, prov, u),
                          ),
                      ],
                    ),
                    // Tapping does NOT switch active user — login screen handles that.
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editarUtilizador(context, null),
        icon: const Icon(Icons.person_add),
        label: const Text('Novo Utilizador'),
      ),
    );
  }

  Future<void> _editarUtilizador(
    BuildContext context,
    Utilizador? existing,
  ) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _UtilizadorForm(existing: existing),
    );
  }

  Future<void> _eliminarUtilizador(
    BuildContext context,
    AppProvider prov,
    Utilizador u,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar utilizador'),
        content: Text('Eliminar "${u.nome}"?'),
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
    if (confirm == true) await prov.deleteUtilizador(u.id);
  }
}

class _UtilizadorForm extends StatefulWidget {
  final Utilizador? existing;
  const _UtilizadorForm({this.existing});

  @override
  State<_UtilizadorForm> createState() => _UtilizadorFormState();
}

class _UtilizadorFormState extends State<_UtilizadorForm> {
  final _nomeCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _senhaCtrl = TextEditingController();
  final _senha2Ctrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _obscure1 = true;
  bool _obscure2 = true;

  bool get _isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();
    if (widget.existing != null) {
      _nomeCtrl.text = widget.existing!.nome;
      _emailCtrl.text = widget.existing!.email;
    }
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _emailCtrl.dispose();
    _senhaCtrl.dispose();
    _senha2Ctrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    final prov = context.read<AppProvider>();
    final senha = _senhaCtrl.text.trim().isEmpty
        ? null
        : _senhaCtrl.text.trim();

    if (_isNew) {
      final novo = Utilizador(
        id: const Uuid().v4(),
        nome: _nomeCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        dataCriacao: DateTime.now(),
        temSenha: senha != null,
      );
      await prov.addUtilizador(novo, senha: senha);
    } else {
      await prov.updateUtilizador(
        widget.existing!.copyWith(
          nome: _nomeCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
        ),
        novaSenha: senha,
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
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isNew ? 'Novo Utilizador' : 'Editar Utilizador',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nomeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nome',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                autofocus: true,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Campo obrigatório'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _emailCtrl,
                decoration: const InputDecoration(
                  labelText: 'E-mail',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                keyboardType: TextInputType.emailAddress,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  final re = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
                  if (!re.hasMatch(v.trim())) return 'E-mail inválido';
                  return null;
                },
              ),
              const SizedBox(height: 14),
              const Divider(),
              Text(
                _isNew
                    ? 'Palavra-passe'
                    : 'Nova palavra-passe (deixe em branco para manter)',
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _senhaCtrl,
                obscureText: _obscure1,
                decoration: InputDecoration(
                  labelText: _isNew ? 'Palavra-passe' : 'Nova palavra-passe',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure1
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(() => _obscure1 = !_obscure1),
                  ),
                ),
                validator: (v) {
                  final s = v?.trim() ?? '';
                  if (_isNew && s.isEmpty) return 'Palavra-passe obrigatória';
                  if (s.isNotEmpty && s.length < 4) {
                    return 'Mínimo 4 caracteres';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _senha2Ctrl,
                obscureText: _obscure2,
                decoration: InputDecoration(
                  labelText: 'Confirmar palavra-passe',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure2
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setState(() => _obscure2 = !_obscure2),
                  ),
                ),
                validator: (v) {
                  if (_senhaCtrl.text.trim().isEmpty) return null;
                  if (v != _senhaCtrl.text) {
                    return 'As palavras-passe não coincidem';
                  }
                  return null;
                },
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
      ),
    );
  }
}
