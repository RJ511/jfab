import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../data/models/contato.dart';
import '../data/providers/app_provider.dart';

class ContactosScreen extends StatelessWidget {
  const ContactosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final contactos = context.watch<AppProvider>().contactos;

    return Scaffold(
      appBar: AppBar(title: const Text('Contactos')),
      body: contactos.isEmpty
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.contacts_outlined, size: 64, color: Colors.grey),
                  SizedBox(height: 12),
                  Text(
                    'Sem contactos guardados',
                    style: TextStyle(color: Colors.grey),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Toque em + para adicionar',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: contactos.length,
              separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
              itemBuilder: (ctx, i) => _ContactoTile(contato: contactos[i]),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _mostrarDialogo(context, null),
        child: const Icon(Icons.add),
      ),
    );
  }

  Future<void> _mostrarDialogo(BuildContext context, Contato? existente) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _ContactoDialog(existente: existente),
    );
  }
}

// ── Tile ──────────────────────────────────────────────────────────────────────

class _ContactoTile extends StatelessWidget {
  final Contato contato;

  const _ContactoTile({required this.contato});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        child: Text(
          contato.nome.isNotEmpty ? contato.nome[0].toUpperCase() : '?',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onPrimaryContainer,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      title: Text(contato.nome),
      subtitle: Text(contato.email),
      trailing: PopupMenuButton<_Acao>(
        onSelected: (acao) async {
          switch (acao) {
            case _Acao.editar:
              if (context.mounted) {
                await showDialog<void>(
                  context: context,
                  builder: (_) => _ContactoDialog(existente: contato),
                );
              }
            case _Acao.apagar:
              if (context.mounted) {
                await _confirmarApagar(context);
              }
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(
            value: _Acao.editar,
            child: ListTile(
              leading: Icon(Icons.edit_outlined),
              title: Text('Editar'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
          PopupMenuItem(
            value: _Acao.apagar,
            child: ListTile(
              leading: Icon(Icons.delete_outline, color: Colors.red),
              title: Text('Apagar', style: TextStyle(color: Colors.red)),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmarApagar(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Apagar contacto'),
        content: Text('Tem a certeza que quer apagar "${contato.nome}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<AppProvider>().deleteContato(contato.id);
    }
  }
}

enum _Acao { editar, apagar }

// ── Dialog ────────────────────────────────────────────────────────────────────

class _ContactoDialog extends StatefulWidget {
  final Contato? existente;

  const _ContactoDialog({this.existente});

  @override
  State<_ContactoDialog> createState() => _ContactoDialogState();
}

class _ContactoDialogState extends State<_ContactoDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nomeCtrl;
  late final TextEditingController _emailCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nomeCtrl = TextEditingController(text: widget.existente?.nome ?? '');
    _emailCtrl = TextEditingController(text: widget.existente?.email ?? '');
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final prov = context.read<AppProvider>();
      if (widget.existente == null) {
        final novo = Contato(
          id: const Uuid().v4(),
          nome: _nomeCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
        );
        await prov.addContato(novo);
      } else {
        await prov.updateContato(
          widget.existente!.copyWith(
            nome: _nomeCtrl.text.trim(),
            email: _emailCtrl.text.trim(),
          ),
        );
      }
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existente != null;
    return AlertDialog(
      title: Text(isEdit ? 'Editar Contacto' : 'Novo Contacto'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nomeCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nome',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Campo obrigatório' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'E-mail',
                prefixIcon: Icon(Icons.email_outlined),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Campo obrigatório';
                final re = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
                if (!re.hasMatch(v.trim())) return 'E-mail inválido';
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _guardar,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(isEdit ? 'Guardar' : 'Adicionar'),
        ),
      ],
    );
  }
}
