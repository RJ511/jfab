import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/providers/app_provider.dart';
import 'contactos_screen.dart';
import 'familias_tipos_screen.dart';
import 'utilizadores_screen.dart';

class ConfiguracoesScreen extends StatelessWidget {
  const ConfiguracoesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<AppProvider>();
    final user = prov.utilizadorAtual;

    return Scaffold(
      appBar: AppBar(title: const Text('Configurações')),
      body: ListView(
        children: [
          // ── Utilizador atual ───────────────────────────────────────────
          _SectionHeader(label: 'Utilizador Ativo'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: ListTile(
              leading: CircleAvatar(
                backgroundImage: null,
                child: Text(
                  user != null && user.nome.isNotEmpty
                      ? user.nome[0].toUpperCase()
                      : '?',
                ),
              ),
              title: Text(user?.nome ?? 'Nenhum utilizador selecionado'),
              subtitle: Text(user?.email ?? ''),
              trailing: const Icon(Icons.swap_horiz),
              onTap: () => _selecionarUtilizador(context, prov),
            ),
          ),
          const SizedBox(height: 8),

          // ── Dados ──────────────────────────────────────────────────────
          _SectionHeader(label: 'Gestão de Dados'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.folder_outlined,
                    color: Colors.blueGrey,
                  ),
                  title: const Text('Famílias e Tipos de Ocorrências'),
                  subtitle: Text(
                    '${prov.familias.length} famílias · ${prov.tipos.length} tipos',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const FamiliasTiposScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: const Icon(
                    Icons.people_outline,
                    color: Colors.blueGrey,
                  ),
                  title: const Text('Utilizadores'),
                  subtitle: Text('${prov.utilizadores.length} utilizadores'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const UtilizadoresScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1, indent: 56),
                ListTile(
                  leading: const Icon(
                    Icons.contacts_outlined,
                    color: Colors.blueGrey,
                  ),
                  title: const Text('Contactos'),
                  subtitle: Text('${prov.contactos.length} contacto(s)'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ContactosScreen()),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // ── Estatísticas ───────────────────────────────────────────────
          _SectionHeader(label: 'Estatísticas'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  _StatRow(
                    label: 'Total de ocorrências',
                    value: '${prov.ocorrencias.length}',
                  ),
                  _StatRow(
                    label: 'Famílias configuradas',
                    value: '${prov.familias.length}',
                  ),
                  _StatRow(
                    label: 'Tipos de ocorrência',
                    value: '${prov.tipos.length}',
                  ),
                  _StatRow(
                    label: 'Utilizadores ativos',
                    value: '${prov.utilizadores.where((u) => u.ativo).length}',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),

          // ── Email (SMTP) ───────────────────────────────────────────────
          _SectionHeader(label: 'Envio de Email (SMTP)'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: ListTile(
              leading: Icon(
                prov.smtpConfigurado
                    ? Icons.mark_email_read
                    : Icons.email_outlined,
                color: prov.smtpConfigurado ? Colors.green : Colors.blueGrey,
              ),
              title: Text(
                prov.smtpConfigurado ? prov.smtpEmail : 'Não configurado',
              ),
              subtitle: Text(
                prov.smtpConfigurado
                    ? '${prov.smtpHost}:${prov.smtpPorta}'
                    : 'Toque para configurar o servidor SMTP',
              ),
              trailing: const Icon(Icons.settings_outlined),
              onTap: () => _configurarSmtp(context, prov),
            ),
          ),
          const SizedBox(height: 8),

          // ── Sobre ──────────────────────────────────────────────────────
          _SectionHeader(label: 'Sobre'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.info_outline,
                    color: Colors.blueGrey,
                  ),
                  title: const Text('JFAB – Ocorrências'),
                  subtitle: const Text('Versão 1.0.0'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Future<void> _selecionarUtilizador(
    BuildContext context,
    AppProvider prov,
  ) async {
    final utilizadores = prov.utilizadores.where((u) => u.ativo).toList();
    if (utilizadores.isEmpty) return;

    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (_) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Mudar Utilizador',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ),
          ...utilizadores.map(
            (u) => ListTile(
              leading: CircleAvatar(child: Text(u.nome[0].toUpperCase())),
              title: Text(u.nome),
              subtitle: Text(u.email),
              trailing: prov.utilizadorAtual?.id == u.id
                  ? const Icon(Icons.check, color: Colors.green)
                  : null,
              onTap: () => Navigator.pop(context, u.id),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ),
    );

    if (selected == null || selected == prov.utilizadorAtual?.id) return;
    if (!context.mounted) return;

    // Require the selected user's password before switching.
    final senhaCtrl = TextEditingController();
    bool obscure = true;
    String? erro;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Palavra-passe'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Introduza a palavra-passe de '
                '"${utilizadores.firstWhere((u) => u.id == selected).nome}"',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: senhaCtrl,
                obscureText: obscure,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Palavra-passe',
                  errorText: erro,
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () => setS(() => obscure = !obscure),
                  ),
                ),
                onSubmitted: (_) => Navigator.pop(ctx, true),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Entrar'),
            ),
          ],
        ),
      ),
    );

    if (ok != true || !context.mounted) return;

    final (loginOk, _, loginError) = await prov.login(selected, senhaCtrl.text);
    senhaCtrl.dispose();

    if (!loginOk && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(loginError ?? 'Falha no login.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _configurarSmtp(BuildContext context, AppProvider prov) async {
    final emailCtrl = TextEditingController(text: prov.smtpEmail);
    // Password is never pre-filled — it is stored encrypted server-side and
    // the server never returns it. An empty field means "keep the current one".
    final senhaCtrl = TextEditingController();
    final hostCtrl = TextEditingController(text: prov.smtpHost);
    final portaCtrl = TextEditingController(text: prov.smtpPorta.toString());
    bool ssl = prov.smtpSsl;
    bool senhaVisivel = false;
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Configuração SMTP'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Para Gmail com verificação em 2 passos, use uma Senha de Aplicação em myaccount.google.com.',
                    style: TextStyle(fontSize: 12, color: Colors.blueGrey),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Email remetente',
                      prefixIcon: Icon(Icons.alternate_email),
                    ),
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: senhaCtrl,
                    obscureText: !senhaVisivel,
                    decoration: InputDecoration(
                      labelText: 'Senha / App Password',
                      hintText: prov.smtpSenha.isNotEmpty
                          ? 'Deixe em branco para manter a senha atual'
                          : '',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(
                          senhaVisivel
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        onPressed: () =>
                            setState(() => senhaVisivel = !senhaVisivel),
                      ),
                    ),
                    validator: (v) {
                      // Required only when no password has been configured yet.
                      if (prov.smtpSenha.isEmpty &&
                          (v == null || v.trim().isEmpty)) {
                        return 'Obrigatório';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: hostCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Host SMTP',
                      prefixIcon: Icon(Icons.dns_outlined),
                      hintText: 'smtp.gmail.com',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: portaCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Porta',
                      prefixIcon: Icon(Icons.numbers),
                      hintText: '587',
                    ),
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    value: ssl,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('SSL (porta 465)'),
                    subtitle: const Text('Desligado = STARTTLS (porta 587)'),
                    onChanged: (v) => setState(() => ssl = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && context.mounted) {
      await prov.setSmtpConfig(
        email: emailCtrl.text.trim(),
        senha: senhaCtrl.text.trim(),
        host: hostCtrl.text.trim().isEmpty
            ? 'smtp.gmail.com'
            : hostCtrl.text.trim(),
        porta: int.tryParse(portaCtrl.text.trim()) ?? 587,
        ssl: ssl,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Configuração SMTP guardada.')),
        );
      }
    }
  }
}

class _SectionHeader extends StatelessWidget {
  final String label;
  const _SectionHeader({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: Colors.grey.shade500,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  final String label;
  final String value;
  const _StatRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 13)),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
