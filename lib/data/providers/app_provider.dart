import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../database.dart';
import '../email_service.dart';
import '../models/contato.dart';
import '../models/familia_ocorrencia.dart';
import '../models/ocorrencia.dart';
import '../models/tipo_ocorrencia.dart';
import '../models/utilizador.dart';

class AppProvider extends ChangeNotifier {
  final DatabaseHelper _db = DatabaseHelper.instance;
  final EmailService _email = EmailService.instance;

  List<FamiliaOcorrencia> _familias = [];
  List<TipoOcorrencia> _tipos = [];
  List<Ocorrencia> _ocorrencias = [];
  List<Utilizador> _utilizadores = [];
  List<Contato> _contactos = [];
  Utilizador? _utilizadorAtual;
  bool _carregando = true;
  String? _erro;
  bool _autenticado = false;

  bool get autenticado => _autenticado;

  // SMTP config (carregado da BD)
  String _smtpEmail = '';
  String _smtpSenha = '';
  String _smtpHost = 'smtp.gmail.com';
  int _smtpPorta = 587;
  bool _smtpSsl = false;

  String get smtpEmail => _smtpEmail;
  String get smtpSenha => _smtpSenha;
  String get smtpHost => _smtpHost;
  int get smtpPorta => _smtpPorta;
  bool get smtpSsl => _smtpSsl;
  bool get smtpConfigurado => _smtpEmail.isNotEmpty && _smtpSenha.isNotEmpty;

  List<FamiliaOcorrencia> get familias => _familias;
  List<TipoOcorrencia> get tipos => _tipos;
  List<Ocorrencia> get ocorrencias => _ocorrencias;
  List<Utilizador> get utilizadores => _utilizadores;
  List<Contato> get contactos => _contactos;
  Utilizador? get utilizadorAtual => _utilizadorAtual;
  bool get carregando => _carregando;
  String? get erro => _erro;

  List<TipoOcorrencia> tiposDaFamilia(String familiaId) =>
      _tipos.where((t) => t.familiaId == familiaId && t.ativo).toList();

  // ── Inicialização ──────────────────────────────────────────────────────────

  Future<void> inicializar() async {
    _carregando = true;
    _erro = null;
    notifyListeners();
    try {
      await _carregarTudo();
      // ignore: avoid_print
      print(
        '[AppProvider] Carregado: ${_familias.length} famílias, '
        '${_tipos.length} tipos, ${_utilizadores.length} utilizadores, '
        '${_ocorrencias.length} ocorrências. '
        'Utilizador atual: ${_utilizadorAtual?.nome ?? "(nenhum)"}',
      );
    } catch (e, st) {
      _erro = e.toString();
      // ignore: avoid_print
      print('[AppProvider] ERRO ao inicializar: $e\n$st');
    } finally {
      _carregando = false;
      notifyListeners();
    }
  }

  Future<void> _carregarTudo() async {
    // ignore: avoid_print
    print('[AppProvider] A carregar dados da BD...');
    _familias = await _db.getFamilias();
    // ignore: avoid_print
    print('[AppProvider]   → famílias: ${_familias.length}');
    _tipos = await _db.getTipos();
    // ignore: avoid_print
    print('[AppProvider]   → tipos: ${_tipos.length}');
    _utilizadores = await _db.getUtilizadores();
    // ignore: avoid_print
    print('[AppProvider]   → utilizadores: ${_utilizadores.length}');
    _ocorrencias = await _db.getOcorrencias();
    // ignore: avoid_print
    print('[AppProvider]   → ocorrências: ${_ocorrencias.length}');
    _contactos = await _db.getContactos();
    // ignore: avoid_print
    print('[AppProvider]   → contactos: ${_contactos.length}');

    final utilizadorId = await _db.getConfiguracao('utilizador_atual_id');
    // ignore: avoid_print
    print('[AppProvider]   → utilizador_atual_id config: $utilizadorId');
    // Only restore the reference; authentication state (_autenticado) is NOT
    // restored — the user must log in again after each cold start.
    if (utilizadorId != null && utilizadorId.isNotEmpty) {
      _utilizadorAtual = _utilizadores
          .where((u) => u.id == utilizadorId)
          .firstOrNull;
    }

    // SMTP config — smtp_senha is never returned in plain text by the server.
    // The server returns '***' when a password is set, null when it isn't.
    _smtpEmail = await _db.getConfiguracao('smtp_email') ?? '';
    _smtpSenha = await _db.getConfiguracao('smtp_senha') ?? '';
    // _smtpSenha is now either '' (not configured) or '***' (configured).
    _smtpHost = await _db.getConfiguracao('smtp_host') ?? 'smtp.gmail.com';
    _smtpPorta =
        int.tryParse(await _db.getConfiguracao('smtp_porta') ?? '') ?? 587;
    _smtpSsl = (await _db.getConfiguracao('smtp_ssl')) == '1';
  }

  Future<void> recarregar() async {
    await _carregarTudo();
    notifyListeners();
  }

  // ── Autenticação ───────────────────────────────────────────────────────────────

  /// Returns (success, setupRequired, errorMessage).
  Future<(bool, bool, String?)> login(String utilizadorId, String senha) async {
    try {
      final result = await _db.loginUtilizador(utilizadorId, senha);
      if (result == null) {
        // 401 / 404 from server: wrong password or invalid user.
        return (false, false, 'Palavra-passe incorreta. Tente de novo.');
      }
      final setupRequired = result['setup_required'] as bool? ?? false;
      _utilizadorAtual = _utilizadores
          .where((u) => u.id == utilizadorId)
          .firstOrNull;
      if (_utilizadorAtual == null) {
        return (false, false, 'Utilizador inválido.');
      }
      _autenticado = true;
      await _db.setConfiguracao('utilizador_atual_id', utilizadorId);
      notifyListeners();
      return (true, setupRequired, null);
    } catch (_) {
      return (
        false,
        false,
        'Falha de ligação ao servidor. Verifique Tailscale e tente novamente.',
      );
    }
  }

  Future<void> logout() async {
    _utilizadorAtual = null;
    _autenticado = false;
    await _db.setConfiguracao('utilizador_atual_id', '');
    notifyListeners();
  }

  Future<void> setPasswordUtilizador(String id, String novaSenha) async {
    final u = _utilizadores.where((u) => u.id == id).firstOrNull;
    if (u == null) return;
    await _db.updateUtilizador(u, novaSenha: novaSenha);
    // Refresh local list to update temSenha flag.
    _utilizadores = await _db.getUtilizadores();
    notifyListeners();
  }

  // ── Utilizador atual ───────────────────────────────────────────────────────

  // ── Configuração SMTP ──────────────────────────────────────────────────────

  Future<void> setSmtpConfig({
    required String email,
    required String senha,
    String host = 'smtp.gmail.com',
    int porta = 587,
    bool ssl = false,
  }) async {
    _smtpEmail = email;
    _smtpHost = host;
    _smtpPorta = porta;
    _smtpSsl = ssl;
    await _db.setConfiguracao('smtp_email', email);
    // Only send the password to the server when it has been explicitly changed
    // (not the '***' placeholder that the server returned as a sentinel).
    if (senha.isNotEmpty && senha != '***') {
      _smtpSenha = '***'; // locally signals that a password is now configured
      await _db.setConfiguracao('smtp_senha', senha);
    }
    await _db.setConfiguracao('smtp_host', host);
    await _db.setConfiguracao('smtp_porta', porta.toString());
    await _db.setConfiguracao('smtp_ssl', ssl ? '1' : '0');
    notifyListeners();
  }

  // ── Envio de email ─────────────────────────────────────────────────────────

  /// Sends the email for [ocorrencia] via SMTP and marks it as sent.
  Future<void> enviarEmailOcorrencia(Ocorrencia ocorrencia) async {
    if (_smtpEmail.isEmpty || _smtpSenha.isEmpty) {
      throw Exception(
        'Configure o email e a senha SMTP nas Configurações antes de enviar.',
      );
    }

    final nomeUtilizador = _utilizadorAtual?.nome ?? '';

    final corpo = ocorrencia.texto
        .replaceAll('[LOCALIZACAO]', ocorrencia.localizacao ?? '[LOCAL]')
        .replaceAll('[LOCALIZAÇÃO]', ocorrencia.localizacao ?? '[LOCAL]')
        .replaceAll('[NOME]', nomeUtilizador);

    // The web implementation sends only para/cc/assunto/corpo — the server
    // reads credentials from its own encrypted DB.
    // The native implementation still needs them passed in, but since all
    // platforms now use the HTTP client, the senha field is ignored here.
    await _email.enviar(
      remetente: _smtpEmail,
      senha: '', // not used — server reads its own encrypted credential
      para: ocorrencia.destinatarios,
      cc: ocorrencia.cc,
      assunto: '[${ocorrencia.numero}] ${ocorrencia.assunto}',
      corpo: corpo,
      fotos: ocorrencia.fotos,
      host: _smtpHost,
      porta: _smtpPorta,
      ssl: _smtpSsl,
    );

    await registrarEnvio(ocorrencia.id);
  }

  // ── Famílias ───────────────────────────────────────────────────────────────

  Future<void> addFamilia(FamiliaOcorrencia f) async {
    await _db.insertFamilia(f);
    _familias = await _db.getFamilias();
    notifyListeners();
  }

  Future<void> updateFamilia(FamiliaOcorrencia f) async {
    await _db.updateFamilia(f);
    final idx = _familias.indexWhere((e) => e.id == f.id);
    if (idx != -1) _familias[idx] = f;
    notifyListeners();
  }

  Future<void> deleteFamilia(String id) async {
    await _db.deleteFamilia(id);
    _familias.removeWhere((e) => e.id == id);
    _tipos.removeWhere((t) => t.familiaId == id);
    notifyListeners();
  }

  // ── Tipos ──────────────────────────────────────────────────────────────────

  Future<void> addTipo(TipoOcorrencia t) async {
    await _db.insertTipo(t);
    _tipos = await _db.getTipos();
    notifyListeners();
  }

  Future<void> updateTipo(TipoOcorrencia t) async {
    await _db.updateTipo(t);
    final idx = _tipos.indexWhere((e) => e.id == t.id);
    if (idx != -1) _tipos[idx] = t;
    notifyListeners();
  }

  Future<void> deleteTipo(String id) async {
    await _db.deleteTipo(id);
    _tipos.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  // ── Ocorrências ────────────────────────────────────────────────────────────

  Future<Ocorrencia> addOcorrencia(Ocorrencia o) async {
    final saved = await _db.insertOcorrencia(o);
    _ocorrencias.insert(0, saved);
    notifyListeners();
    return saved;
  }

  Future<void> updateOcorrencia(Ocorrencia o) async {
    final updated = o.copyWith(dataAtualizacao: DateTime.now());
    await _db.updateOcorrencia(updated);
    final idx = _ocorrencias.indexWhere((e) => e.id == updated.id);
    if (idx != -1) {
      _ocorrencias[idx] = updated;
    }
    notifyListeners();
  }

  Future<void> atualizarEstado(String id, EstadoOcorrencia estado) async {
    final idx = _ocorrencias.indexWhere((e) => e.id == id);
    if (idx == -1) return;
    final updated = _ocorrencias[idx].copyWith(
      estado: estado,
      dataAtualizacao: DateTime.now(),
    );
    await _db.updateOcorrencia(updated);
    _ocorrencias[idx] = updated;
    notifyListeners();
  }

  Future<void> registrarEnvio(String id) async {
    final idx = _ocorrencias.indexWhere((e) => e.id == id);
    if (idx == -1) return;
    final now = DateTime.now();
    final updated = _ocorrencias[idx].copyWith(
      estado: EstadoOcorrencia.enviada,
      dataEnvio: now,
      dataAtualizacao: now,
    );
    await _db.updateOcorrencia(updated);
    _ocorrencias[idx] = updated;
    notifyListeners();
  }

  Future<void> deleteOcorrencia(String id) async {
    await _db.deleteOcorrencia(id);
    _ocorrencias.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  // ── Utilizadores ──────────────────────────────────────────────────────────

  Future<void> addUtilizador(Utilizador u, {String? senha}) async {
    await _db.insertUtilizador(u, senha: senha);
    _utilizadores = await _db.getUtilizadores();
    notifyListeners();
  }

  Future<void> updateUtilizador(Utilizador u, {String? novaSenha}) async {
    await _db.updateUtilizador(u, novaSenha: novaSenha);
    final idx = _utilizadores.indexWhere((e) => e.id == u.id);
    if (idx != -1) _utilizadores[idx] = u;
    notifyListeners();
  }

  Future<void> deleteUtilizador(String id) async {
    await _db.deleteUtilizador(id);
    _utilizadores.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  // ── Fotos ──────────────────────────────────────────────────────────────────

  Future<String?> capturarFoto(ImageSource fonte) async {
    final picker = ImagePicker();
    final xfile = await picker.pickImage(
      source: fonte,
      imageQuality: 80,
      maxWidth: 1920,
    );
    if (xfile == null) return null; // utilizador cancelou
    if (kIsWeb) {
      final bytes = await xfile.readAsBytes();
      final rawExt = xfile.name.contains('.')
          ? xfile.name.split('.').last.toLowerCase()
          : 'jpg';
      return _db.uploadFoto(bytes, rawExt);
    }
    return _copiarFoto(xfile.path);
  }

  Future<String> _copiarFoto(String srcPath) async {
    final dir = await getApplicationDocumentsDirectory();
    final fotosDir = Directory('${dir.path}/jfab_fotos');
    await fotosDir.create(recursive: true);
    const uuid = Uuid();
    final ext = srcPath.split('.').last.toLowerCase();
    final dest = '${fotosDir.path}/${uuid.v4()}.$ext';
    await File(srcPath).copy(dest);
    return dest;
  }

  Future<void> removerFoto(String path) async {
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  // ── Stats ──────────────────────────────────────────────────────────────────

  Future<Map<String, int>> getEstatisticas({String? utilizadorId}) async {
    return _db.getEstatisticas(utilizadorId: utilizadorId);
  }

  // ── Contactos ──────────────────────────────────────────────────────────────

  Future<void> addContato(Contato c) async {
    await _db.insertContato(c);
    _contactos = await _db.getContactos();
    notifyListeners();
  }

  Future<void> updateContato(Contato c) async {
    await _db.updateContato(c);
    final idx = _contactos.indexWhere((e) => e.id == c.id);
    if (idx != -1) _contactos[idx] = c;
    notifyListeners();
  }

  Future<void> deleteContato(String id) async {
    await _db.deleteContato(id);
    _contactos.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  List<Ocorrencia> ocorrenciasFiltradas({
    String? utilizadorId,
    EstadoOcorrencia? estado,
    String? familiaId,
    String? tipoId,
    String? query,
  }) {
    return _ocorrencias.where((o) {
      if (utilizadorId != null && o.utilizadorId != utilizadorId) return false;
      if (estado != null && o.estado != estado) return false;
      if (familiaId != null && o.familiaId != familiaId) return false;
      if (tipoId != null && o.tipoId != tipoId) return false;
      if (query != null && query.isNotEmpty) {
        final q = query.toLowerCase();
        return o.numero.toLowerCase().contains(q) ||
            o.assunto.toLowerCase().contains(q) ||
            o.tipoNome.toLowerCase().contains(q) ||
            o.familiaNome.toLowerCase().contains(q) ||
            (o.localizacao?.toLowerCase().contains(q) ?? false);
      }
      return true;
    }).toList();
  }

  String nomeUtilizador(String id) =>
      _utilizadores.where((u) => u.id == id).firstOrNull?.nome ?? id;
}
