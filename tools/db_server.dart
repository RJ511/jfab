/// Servidor HTTP da BD JFAB.
///
/// Uso:
///   cd tools
///   dart pub get
///   dart run db_server.dart
///
/// Endpoints:
///   GET    /                          → resumo HTML
///   GET    /familias                  → listar (JSON)
///   POST   /familias                  → inserir
///   PUT    /familias/:id              → actualizar
///   DELETE /familias/:id              → apagar
///   GET    /tipos[?familia_id=]       → listar
///   POST   /tipos
///   PUT    /tipos/:id
///   DELETE /tipos/:id
///   GET    /ocorrencias[?utilizador_id=&estado=&familia_id=]
///   GET    /ocorrencias/:id
///   POST   /ocorrencias               → inserir (número gerado automaticamente)
///   PUT    /ocorrencias/:id
///   DELETE /ocorrencias/:id
///   GET    /utilizadores
///   GET    /utilizadores/:id
///   POST   /utilizadores
///   PUT    /utilizadores/:id
///   DELETE /utilizadores/:id
///   GET    /configuracoes
///   GET    /configuracoes/:chave
///   POST   /configuracoes             → upsert {chave, valor}
///   GET    /stats[?utilizador_id=]
///   POST   /reset                     → apaga e recria a BD
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';

late Database _db;
late String _dbPath;
late enc.Encrypter _encrypter;

/// Config keys whose values are encrypted in the DB and never returned in
/// plain text over the network.
const _secretKeys = {'smtp_senha'};

// ─────────────────────────────────────────────────────────────────────────────
// Entrada
// ─────────────────────────────────────────────────────────────────────────────

Future<void> main(List<String> args) async {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  // ── CLI args ─────────────────────────────────────────────────────────────
  // Usage: dart run db_server.dart [--address=0.0.0.0] [--port=8080]
  // Examples:
  //   dart run db_server.dart                          → 0.0.0.0:8080
  //   dart run db_server.dart --address=100.x.x.x     → Tailscale IP
  //   dart run db_server.dart --port=9090
  String bindAddress = '0.0.0.0';
  int bindPort = 8181;
  for (final arg in args) {
    if (arg.startsWith('--address=')) {
      bindAddress = arg.substring('--address='.length);
    } else if (arg.startsWith('--port=')) {
      bindPort = int.parse(arg.substring('--port='.length));
    }
  }

  // ── Encryption key ───────────────────────────────────────────────────────
  // A 32-byte AES-256 key is stored in jfab.key next to the DB.
  // If the file does not exist it is generated once and saved.
  final keyPath = p.join(Directory.current.path, 'jfab.key');
  final keyFile = File(keyPath);
  late enc.Key aesKey;
  if (keyFile.existsSync()) {
    aesKey = enc.Key.fromBase64(keyFile.readAsStringSync().trim());
  } else {
    aesKey = enc.Key.fromSecureRandom(32);
    keyFile.writeAsStringSync(aesKey.base64);
    print('  Chave de cifra gerada: $keyPath');
  }
  _encrypter = enc.Encrypter(enc.AES(aesKey, mode: enc.AESMode.cbc));

  _dbPath = p.join(Directory.current.path, 'jfab_test.db');
  _db = await _openDb(_dbPath);

  final server = await HttpServer.bind(bindAddress, bindPort);
  final displayAddress =
      bindAddress == '0.0.0.0' ? 'todas as interfaces' : bindAddress;

  print('');
  print('╔══════════════════════════════════════════════════════╗');
  print(
      '║   JFAB DB Server  →  http://$bindAddress:$bindPort${' ' * (18 - bindAddress.length - bindPort.toString().length)}║');
  print('╠══════════════════════════════════════════════════════╣');
  print('║  GET  /                   resumo de todas tabelas    ║');
  print('║  GET  /utilizadores                                  ║');
  print('║  GET  /familias                                      ║');
  print('║  GET  /tipos                                         ║');
  print('║  GET  /ocorrencias                                   ║');
  print('║  GET  /configuracoes                                 ║');
  print('║  POST /email/enviar       enviar email via SMTP      ║');
  print('║  POST /reset              apaga e recria a BD        ║');
  print('╚══════════════════════════════════════════════════════╝');
  print('  Endereço : $displayAddress:$bindPort');
  print('  Base de dados: $_dbPath');
  print('  Ctrl+C para parar.');
  print('  Para usar com Tailscale:');
  print('    dart run db_server.dart --address=0.0.0.0 --port=8181');
  print('  No cliente Flutter:');
  print(
      '    flutter run -d chrome --dart-define=SERVER_URL=http://<tailscale-ip>:$bindPort');
  print('');

  await for (final req in server) {
    _handle(req);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CORS
// ─────────────────────────────────────────────────────────────────────────────

void _cors(HttpRequest req) {
  req.response.headers
    ..add('Access-Control-Allow-Origin', '*')
    ..add('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS')
    ..add('Access-Control-Allow-Headers', 'Content-Type, Accept');
}

// ─────────────────────────────────────────────────────────────────────────────
// Router
// ─────────────────────────────────────────────────────────────────────────────

Future<void> _handle(HttpRequest req) async {
  _cors(req);

  // Handle CORS preflight
  if (req.method == 'OPTIONS') {
    req.response.statusCode = 204;
    await req.response.close();
    return;
  }

  final segments = req.uri.pathSegments;
  final resource = segments.isEmpty ? '' : segments[0];
  final id = segments.length >= 2 ? Uri.decodeComponent(segments[1]) : null;
  final method = req.method;

  print('[$method] /${segments.join('/')} ${req.uri.query}');

  try {
    switch (resource) {
      case '' when method == 'GET':
        await _summary(req);
      case 'familias':
        await _routeCrud(req, method, id,
            list: () => _listFamilias(req),
            insert: () => _insertFamilia(req),
            update: () => _updateFamilia(req, id!),
            delete: () => _deleteFamilia(req, id!));
      case 'tipos':
        await _routeCrud(req, method, id,
            list: () => _listTipos(req),
            insert: () => _insertTipo(req),
            update: () => _updateTipo(req, id!),
            delete: () => _deleteTipo(req, id!));
      case 'ocorrencias':
        if (method == 'GET' && id != null) {
          await _getOcorrencia(req, id);
        } else {
          await _routeCrud(req, method, id,
              list: () => _listOcorrencias(req),
              insert: () => _insertOcorrencia(req),
              update: () => _updateOcorrencia(req, id!),
              delete: () => _deleteOcorrencia(req, id!));
        }
      case 'utilizadores':
        if (method == 'GET' && id != null) {
          await _getUtilizador(req, id);
        } else {
          await _routeCrud(req, method, id,
              list: () => _listUtilizadores(req),
              insert: () => _insertUtilizador(req),
              update: () => _updateUtilizador(req, id!),
              delete: () => _deleteUtilizador(req, id!));
        }
      case 'configuracoes':
        if (method == 'GET' && id != null) {
          await _getConfiguracao(req, id);
        } else if (method == 'GET') {
          await _table(req, 'configuracoes');
        } else if (method == 'POST') {
          await _setConfiguracao(req);
        } else {
          _notFound(req);
        }
      case 'contactos':
        await _routeCrud(req, method, id,
            list: () => _listContactos(req),
            insert: () => _insertContato(req),
            update: () => _updateContato(req, id!),
            delete: () => _deleteContato(req, id!));
      case 'stats' when method == 'GET':
        await _stats(req);
      case 'auth' when method == 'POST' && id == 'login':
        await _authLogin(req);
      case 'email' when method == 'POST' && id == 'enviar':
        await _enviarEmail(req);
      case 'fotos':
        if (method == 'POST' && id == null) {
          await _uploadFoto(req);
        } else if (method == 'GET' && id != null) {
          await _serveFoto(req, id);
        } else {
          _notFound(req);
        }
      case 'reset' when method == 'POST':
        await _reset(req);
      default:
        _notFound(req);
    }
  } catch (e, st) {
    print('ERRO: $e\n$st');
    req.response
      ..statusCode = 500
      ..headers.contentType = ContentType.json
      ..write(jsonEncode({'error': e.toString()}));
    await req.response.close();
  }
}

Future<void> _routeCrud(
  HttpRequest req,
  String method,
  String? id, {
  required Future<void> Function() list,
  required Future<void> Function() insert,
  required Future<void> Function() update,
  required Future<void> Function() delete,
}) async {
  if (method == 'GET' && id == null) {
    await list();
  } else if (method == 'POST' && id == null) {
    await insert();
  } else if (method == 'PUT' && id != null) {
    await update();
  } else if (method == 'DELETE' && id != null) {
    await delete();
  } else {
    _notFound(req);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Body / response helpers
// ─────────────────────────────────────────────────────────────────────────────

Future<Map<String, dynamic>> _readBody(HttpRequest req) async {
  final raw = await utf8.decoder.bind(req).join();
  return jsonDecode(raw) as Map<String, dynamic>;
}

void _json(HttpRequest req, dynamic data, {int status = 200}) {
  req.response
    ..statusCode = status
    ..headers.contentType = ContentType.json
    ..write(jsonEncode(data));
  req.response.close();
}

// ─────────────────────────────────────────────────────────────────────────────
// Famílias
// ─────────────────────────────────────────────────────────────────────────────

Future<void> _listFamilias(HttpRequest req) async {
  final rows = await _db.query('familias_ocorrencia', orderBy: 'ordem ASC');
  _json(req, rows);
}

Future<void> _insertFamilia(HttpRequest req) async {
  final body = await _readBody(req);
  await _db.insert('familias_ocorrencia', body);
  _json(req, {'ok': true}, status: 201);
}

Future<void> _updateFamilia(HttpRequest req, String id) async {
  final body = await _readBody(req);
  body.remove('id');
  await _db
      .update('familias_ocorrencia', body, where: 'id = ?', whereArgs: [id]);
  _json(req, {'ok': true});
}

Future<void> _deleteFamilia(HttpRequest req, String id) async {
  await _db
      .delete('tipos_ocorrencia', where: 'familia_id = ?', whereArgs: [id]);
  await _db.delete('familias_ocorrencia', where: 'id = ?', whereArgs: [id]);
  _json(req, {'ok': true});
}

// ─────────────────────────────────────────────────────────────────────────────
// Tipos
// ─────────────────────────────────────────────────────────────────────────────

Future<void> _listTipos(HttpRequest req) async {
  final familiaId = req.uri.queryParameters['familia_id'];
  final rows = await _db.query(
    'tipos_ocorrencia',
    where: familiaId != null ? 'familia_id = ?' : null,
    whereArgs: familiaId != null ? [familiaId] : null,
    orderBy: 'nome ASC',
  );
  _json(req, rows);
}

Future<void> _insertTipo(HttpRequest req) async {
  final body = await _readBody(req);
  await _db.insert('tipos_ocorrencia', body);
  _json(req, {'ok': true}, status: 201);
}

Future<void> _updateTipo(HttpRequest req, String id) async {
  final body = await _readBody(req);
  body.remove('id');
  await _db.update('tipos_ocorrencia', body, where: 'id = ?', whereArgs: [id]);
  _json(req, {'ok': true});
}

Future<void> _deleteTipo(HttpRequest req, String id) async {
  await _db.delete('tipos_ocorrencia', where: 'id = ?', whereArgs: [id]);
  _json(req, {'ok': true});
}

// ─────────────────────────────────────────────────────────────────────────────
// Ocorrências
// ─────────────────────────────────────────────────────────────────────────────

Future<void> _listOcorrencias(HttpRequest req) async {
  final q = req.uri.queryParameters;
  final conditions = <String>[];
  final args = <dynamic>[];
  if (q['utilizador_id'] != null) {
    conditions.add('utilizador_id = ?');
    args.add(q['utilizador_id']);
  }
  if (q['estado'] != null) {
    conditions.add('estado = ?');
    args.add(q['estado']);
  }
  if (q['familia_id'] != null) {
    conditions.add('familia_id = ?');
    args.add(q['familia_id']);
  }
  final rows = await _db.query(
    'ocorrencias',
    where: conditions.isEmpty ? null : conditions.join(' AND '),
    whereArgs: args.isEmpty ? null : args,
    orderBy: 'data_criacao DESC',
  );
  _json(req, rows);
}

Future<void> _getOcorrencia(HttpRequest req, String id) async {
  final rows = await _db.query('ocorrencias',
      where: 'id = ?', whereArgs: [id], limit: 1);
  if (rows.isEmpty) {
    _json(req, {'error': 'not found'}, status: 404);
  } else {
    _json(req, rows.first);
  }
}

Future<String> _gerarNumero() async {
  final year = DateTime.now().year;
  final count = (await _db.rawQuery(
        "SELECT COUNT(*) as n FROM ocorrencias WHERE numero LIKE 'OC-$year-%'",
      ))
          .first['n'] as int? ??
      0;
  return 'OC-$year-${(count + 1).toString().padLeft(3, '0')}';
}

Future<void> _insertOcorrencia(HttpRequest req) async {
  final body = await _readBody(req);
  body['numero'] = await _gerarNumero();
  await _db.insert('ocorrencias', body);
  final created = (await _db.query('ocorrencias',
          where: 'id = ?', whereArgs: [body['id']], limit: 1))
      .first;
  _json(req, created, status: 201);
}

Future<void> _updateOcorrencia(HttpRequest req, String id) async {
  final body = await _readBody(req);
  body.remove('id');
  body.remove('numero');
  await _db.update('ocorrencias', body, where: 'id = ?', whereArgs: [id]);
  _json(req, {'ok': true});
}

Future<void> _deleteOcorrencia(HttpRequest req, String id) async {
  await _db.delete('ocorrencias', where: 'id = ?', whereArgs: [id]);
  _json(req, {'ok': true});
}

// ─────────────────────────────────────────────────────────────────────────────
// Utilizadores
// ─────────────────────────────────────────────────────────────────────────────

/// Never expose senha_hash over the network. Instead add a bool tem_senha.
Map<String, dynamic> _maskUtilizador(Map<String, dynamic> row) {
  final m = Map<String, dynamic>.from(row);
  final hash = m.remove('senha_hash');
  m['tem_senha'] = hash != null && (hash as String).isNotEmpty;
  return m;
}

Future<void> _listUtilizadores(HttpRequest req) async {
  final rows = await _db.query('utilizadores', orderBy: 'nome ASC');
  _json(req, rows.map(_maskUtilizador).toList());
}

Future<void> _getUtilizador(HttpRequest req, String id) async {
  final rows = await _db.query('utilizadores',
      where: 'id = ?', whereArgs: [id], limit: 1);
  if (rows.isEmpty) {
    _json(req, {'error': 'not found'}, status: 404);
  } else {
    _json(req, _maskUtilizador(rows.first));
  }
}

Future<void> _insertUtilizador(HttpRequest req) async {
  final body = await _readBody(req);
  final senha = body.remove('senha') as String?;
  body.remove('tem_senha');
  if (senha != null && senha.isNotEmpty) {
    body['senha_hash'] = _hashSenha(senha);
  }
  await _db.insert('utilizadores', body);
  _json(req, {'ok': true}, status: 201);
}

Future<void> _updateUtilizador(HttpRequest req, String id) async {
  final body = await _readBody(req);
  body.remove('id');
  body.remove('tem_senha');
  final senha = body.remove('senha') as String?;
  if (senha != null && senha.isNotEmpty) {
    body['senha_hash'] = _hashSenha(senha);
  } else {
    // Do not touch the existing hash if no new password is provided.
    body.remove('senha_hash');
  }
  await _db.update('utilizadores', body, where: 'id = ?', whereArgs: [id]);
  _json(req, {'ok': true});
}

Future<void> _deleteUtilizador(HttpRequest req, String id) async {
  await _db.delete('utilizadores', where: 'id = ?', whereArgs: [id]);
  _json(req, {'ok': true});
}

// ─────────────────────────────────────────────────────────────────────────────
// Autenticação
// ─────────────────────────────────────────────────────────────────────────────

String _hashSenha(String senha) {
  final bytes = utf8.encode(senha);
  return sha256.convert(bytes).toString();
}

Future<void> _authLogin(HttpRequest req) async {
  final body = await _readBody(req);
  final id = body['id'] as String?;
  final senha = body['senha'] as String? ?? '';

  if (id == null || id.isEmpty) {
    _json(req, {'error': 'id obrigatório'}, status: 400);
    return;
  }

  final rows = await _db.query(
    'utilizadores',
    where: 'id = ? AND ativo = 1',
    whereArgs: [id],
    limit: 1,
  );

  if (rows.isEmpty) {
    _json(req, {'error': 'Utilizador não encontrado'}, status: 404);
    return;
  }

  final user = rows.first;
  final storedHash = user['senha_hash'] as String?;

  bool loginOk;
  bool setupRequired = false;

  if (storedHash == null || storedHash.isEmpty) {
    // No password set yet — allow login with any value, mark setup required.
    loginOk = true;
    setupRequired = true;
  } else {
    loginOk = _hashSenha(senha) == storedHash;
  }

  if (!loginOk) {
    _json(req, {'error': 'Palavra-passe incorreta'}, status: 401);
    return;
  }

  _json(req, {
    'ok': true,
    'setup_required': setupRequired,
    'user': _maskUtilizador(user),
  });
}

// ─────────────────────────────────────────────────────────────────────────────
// Configurações
// ─────────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────────
// Crypto helpers
// ─────────────────────────────────────────────────────────────────────────────

String _encryptValue(String plain) {
  final iv = enc.IV.fromSecureRandom(16);
  final cipher = _encrypter.encrypt(plain, iv: iv);
  return '${iv.base64}:${cipher.base64}';
}

String _decryptValue(String stored) {
  final idx = stored.indexOf(':');
  final iv = enc.IV.fromBase64(stored.substring(0, idx));
  return _encrypter.decrypt64(stored.substring(idx + 1), iv: iv);
}

/// Read a config value from the DB, decrypting if it is a secret key.
Future<String?> _readCfg(String chave) async {
  final rows = await _db.query('configuracoes',
      where: 'chave = ?', whereArgs: [chave], limit: 1);
  if (rows.isEmpty) return null;
  final val = rows.first['valor'] as String?;
  if (val == null) return null;
  if (_secretKeys.contains(chave)) return _decryptValue(val);
  return val;
}

// ─────────────────────────────────────────────────────────────────────────────
// Configurações
// ─────────────────────────────────────────────────────────────────────────────

Future<void> _getConfiguracao(HttpRequest req, String chave) async {
  final rows = await _db.query('configuracoes',
      where: 'chave = ?', whereArgs: [chave], limit: 1);
  if (rows.isEmpty) {
    _json(req, {'chave': chave, 'valor': null});
  } else if (_secretKeys.contains(chave)) {
    // Never return secret values over the network — just indicate configured.
    _json(req, {'chave': chave, 'valor': '***'});
  } else {
    _json(req, rows.first);
  }
}

Future<void> _setConfiguracao(HttpRequest req) async {
  final body = await _readBody(req);
  final chave = body['chave'] as String? ?? '';
  // Encrypt secret values before storing.
  if (_secretKeys.contains(chave) && body['valor'] is String) {
    body['valor'] = _encryptValue(body['valor'] as String);
  }
  await _db.insert('configuracoes', body,
      conflictAlgorithm: ConflictAlgorithm.replace);
  _json(req, {'ok': true});
}

// ─────────────────────────────────────────────────────────────────────────────
// Contactos
// ─────────────────────────────────────────────────────────────────────────────

Future<void> _listContactos(HttpRequest req) async {
  final rows = await _db.query('contactos', orderBy: 'nome ASC');
  _json(req, rows);
}

Future<void> _insertContato(HttpRequest req) async {
  final body = await _readBody(req);
  await _db.insert('contactos', body);
  _json(req, {'ok': true}, status: 201);
}

Future<void> _updateContato(HttpRequest req, String id) async {
  final body = await _readBody(req);
  body.remove('id');
  await _db.update('contactos', body, where: 'id = ?', whereArgs: [id]);
  _json(req, {'ok': true});
}

Future<void> _deleteContato(HttpRequest req, String id) async {
  await _db.delete('contactos', where: 'id = ?', whereArgs: [id]);
  _json(req, {'ok': true});
}

// ─────────────────────────────────────────────────────────────────────────────
// Stats
// ─────────────────────────────────────────────────────────────────────────────

Future<void> _stats(HttpRequest req) async {
  final utilizadorId = req.uri.queryParameters['utilizador_id'];
  final where = utilizadorId != null ? 'WHERE utilizador_id = ?' : '';
  final args = utilizadorId != null ? [utilizadorId] : <dynamic>[];
  final rows = await _db.rawQuery(
    'SELECT estado, COUNT(*) as total FROM ocorrencias $where GROUP BY estado',
    args,
  );
  final result = {for (final r in rows) r['estado'] as String: r['total']};
  _json(req, result);
}

// ─────────────────────────────────────────────────────────────────────────────
// Email via SMTP
// ─────────────────────────────────────────────────────────────────────────────

Future<void> _enviarEmail(HttpRequest req) async {
  final body = await _readBody(req);

  // Credentials always come from the server-side DB — never from the request.
  // _readCfg transparently decrypts secret keys.
  final remetente = await _readCfg('smtp_email') ?? '';
  final senha = await _readCfg('smtp_senha') ?? '';
  final host = await _readCfg('smtp_host') ?? 'smtp.gmail.com';
  final porta = int.tryParse(await _readCfg('smtp_porta') ?? '') ?? 587;
  final ssl = (await _readCfg('smtp_ssl')) == '1';

  if (remetente.isEmpty || senha.isEmpty) {
    _json(req, {'error': 'Credenciais SMTP não configuradas no servidor.'},
        status: 400);
    return;
  }

  final para = (body['para'] as List?)?.cast<String>() ?? [];
  final cc = (body['cc'] as List?)?.cast<String>() ?? [];
  final assunto = body['assunto'] as String? ?? '';
  final corpo = body['corpo'] as String? ?? '';
  final fotosUrls = List<String>.from(
    (body['fotos'] as List?) ?? const [],
  );

  if (para.isEmpty) {
    _json(req, {'error': 'Nenhum destinatário indicado.'}, status: 400);
    return;
  }

  final smtp = SmtpServer(
    host,
    port: porta,
    ssl: ssl,
    username: remetente,
    password: senha,
  );

  final message = Message()
    ..from = Address(remetente)
    ..recipients.addAll(para)
    ..ccRecipients.addAll(cc)
    ..subject = assunto
    ..text = corpo;

  // Attach photos stored on the server.
  final fotosDir = Directory(p.join(Directory.current.path, 'jfab_fotos'));
  print('[EMAIL] ${fotosUrls.length} foto(s) a anexar: $fotosUrls');
  for (final fotoUrl in fotosUrls) {
    try {
      final filename = Uri.parse(fotoUrl).pathSegments.last;
      if (filename.isEmpty || filename.contains('..')) {
        print('[EMAIL] URL de foto ignorada (inválida): $fotoUrl');
        continue;
      }
      final file = File(p.join(fotosDir.path, filename));
      if (await file.exists()) {
        message.attachments.add(FileAttachment(file));
        print('[EMAIL] Foto anexada: ${file.path}');
      } else {
        print('[EMAIL] Ficheiro não encontrado: ${file.path}');
      }
    } catch (e) {
      print('[EMAIL] Erro ao anexar foto $fotoUrl: $e');
    }
  }

  try {
    await send(message, smtp);
    print('[EMAIL] Enviado para ${para.join(', ')} — "$assunto"');
    _json(req, {'ok': true});
  } on MailerException catch (e) {
    final detail = e.problems.map((p) => p.msg).join('; ');
    _json(req, {'error': detail}, status: 500);
  }
}

Future<void> _uploadFoto(HttpRequest req) async {
  final body = await _readBody(req);
  final base64Data = body['data'] as String;
  final rawExt = (body['ext'] as String? ?? 'jpg').toLowerCase();
  // Allow only safe image extensions.
  final ext =
      {'jpg', 'jpeg', 'png', 'gif', 'webp'}.contains(rawExt) ? rawExt : 'jpg';
  final bytes = base64Decode(base64Data);

  final fotosDir = Directory(p.join(Directory.current.path, 'jfab_fotos'));
  await fotosDir.create(recursive: true);
  const uid = Uuid();
  final filename = '${uid.v4()}.$ext';
  await File(p.join(fotosDir.path, filename)).writeAsBytes(bytes);
  _json(req, {'url': '/fotos/$filename'}, status: 201);
}

Future<void> _serveFoto(HttpRequest req, String filename) async {
  // Reject any path traversal attempt.
  if (filename.contains('/') ||
      filename.contains('\\') ||
      filename.contains('..')) {
    req.response.statusCode = 400;
    await req.response.close();
    return;
  }
  final fotosDir = Directory(p.join(Directory.current.path, 'jfab_fotos'));
  final file = File(p.join(fotosDir.path, filename));
  if (!await file.exists()) {
    req.response.statusCode = 404;
    await req.response.close();
    return;
  }
  final ext = filename.split('.').last.toLowerCase();
  final contentType = switch (ext) {
    'jpg' || 'jpeg' => ContentType('image', 'jpeg'),
    'png' => ContentType('image', 'png'),
    'gif' => ContentType('image', 'gif'),
    'webp' => ContentType('image', 'webp'),
    _ => ContentType('application', 'octet-stream'),
  };
  _cors(req);
  req.response.headers.contentType = contentType;
  await req.response.addStream(file.openRead());
  await req.response.close();
}

Future<void> _summary(HttpRequest req) async {
  final counts = <String, int>{};
  for (final t in [
    'utilizadores',
    'familias_ocorrencia',
    'tipos_ocorrencia',
    'ocorrencias',
    'configuracoes',
  ]) {
    final rows = await _db.rawQuery('SELECT COUNT(*) as n FROM $t');
    counts[t] = rows.first['n'] as int;
  }

  final buffer = StringBuffer();
  buffer.writeln('<!DOCTYPE html><html><head>');
  buffer.writeln('<meta charset="utf-8">');
  buffer.writeln('<title>JFAB DB</title>');
  buffer.writeln('<style>');
  buffer.writeln(
      'body{font-family:sans-serif;margin:2em;background:#f5f5f5;color:#222}');
  buffer.writeln(
      'h1{color:#1565c0}a{color:#1565c0;text-decoration:none;font-weight:bold}');
  buffer.writeln(
      'table{border-collapse:collapse;width:100%;background:#fff;border-radius:8px;overflow:hidden;box-shadow:0 1px 4px #0002}');
  buffer.writeln(
      'th{background:#1565c0;color:#fff;padding:10px 16px;text-align:left}');
  buffer.writeln('td{padding:8px 16px;border-bottom:1px solid #eee}');
  buffer.writeln('tr:last-child td{border-bottom:none}');
  buffer.writeln('tr:hover td{background:#e3f2fd}');
  buffer.writeln(
      '.badge{background:#1565c0;color:#fff;padding:2px 10px;border-radius:12px;font-size:.85em}');
  buffer.writeln('</style></head><body>');
  buffer.writeln('<h1>JFAB – Base de Dados de Diagnóstico</h1>');
  buffer.writeln('<p>Ficheiro: <code>$_dbPath</code></p>');
  buffer.writeln('<table>');
  buffer.writeln('<tr><th>Tabela</th><th>Registos</th><th>Ver</th></tr>');

  final links = {
    'utilizadores': '/utilizadores',
    'familias_ocorrencia': '/familias',
    'tipos_ocorrencia': '/tipos',
    'ocorrencias': '/ocorrencias',
    'configuracoes': '/configuracoes',
  };

  for (final entry in counts.entries) {
    buffer.writeln(
        '<tr><td>${entry.key}</td><td><span class="badge">${entry.value}</span></td>'
        '<td><a href="${links[entry.key]}">→ ver</a></td></tr>');
  }
  buffer.writeln('</table>');
  buffer.writeln(
      '<br><form method="post" action="/reset"><button style="background:#c62828;color:#fff;border:none;padding:8px 20px;border-radius:4px;cursor:pointer">🗑 Reset BD (apaga tudo e recria)</button></form>');
  buffer.writeln('</body></html>');

  req.response
    ..statusCode = 200
    ..headers.contentType = ContentType.html
    ..write(buffer.toString());
  await req.response.close();
}

Future<void> _table(HttpRequest req, String tableName) async {
  final rawRows = await _db.query(tableName);

  // Mask secret config values before sending over the network.
  final rows = tableName == 'configuracoes'
      ? rawRows.map((r) {
          final chave = r['chave'] as String? ?? '';
          return _secretKeys.contains(chave)
              ? {...r, 'valor': '***'}
              : Map<String, Object?>.from(r);
        }).toList()
      : rawRows;

  if (req.headers.value('accept')?.contains('application/json') == true) {
    _json(req, rows);
    return;
  }

  final buffer = StringBuffer();
  buffer.writeln('<!DOCTYPE html><html><head>');
  buffer.writeln('<meta charset="utf-8">');
  buffer.writeln('<title>$tableName – JFAB DB</title>');
  buffer.writeln('<style>');
  buffer.writeln(
      'body{font-family:sans-serif;margin:2em;background:#f5f5f5;color:#222}');
  buffer.writeln('h1{color:#1565c0}a{color:#1565c0}');
  buffer.writeln(
      'table{border-collapse:collapse;width:100%;background:#fff;border-radius:8px;overflow:hidden;box-shadow:0 1px 4px #0002}');
  buffer.writeln(
      'th{background:#1565c0;color:#fff;padding:10px 16px;text-align:left;white-space:nowrap}');
  buffer.writeln(
      'td{padding:8px 16px;border-bottom:1px solid #eee;max-width:400px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}');
  buffer.writeln('tr:hover td{background:#e3f2fd}');
  buffer.writeln('.empty{color:#999;font-style:italic}');
  buffer.writeln('</style></head><body>');
  buffer.writeln('<p><a href="/">← voltar</a></p>');
  buffer.writeln('<h1>$tableName</h1>');
  buffer.writeln('<p>${rows.length} registo(s)</p>');

  if (rows.isEmpty) {
    buffer.writeln('<p class="empty">Tabela vazia.</p>');
  } else {
    buffer.writeln('<table>');
    buffer.writeln('<tr>');
    for (final col in rows.first.keys) {
      buffer.writeln('<th>$col</th>');
    }
    buffer.writeln('</tr>');
    for (final row in rows) {
      buffer.writeln('<tr>');
      for (final val in row.values) {
        final display = val?.toString() ?? '<null>';
        buffer.writeln('<td title="${_esc(display)}">${_esc(display)}</td>');
      }
      buffer.writeln('</tr>');
    }
    buffer.writeln('</table>');
  }
  buffer.writeln('</body></html>');

  req.response
    ..statusCode = 200
    ..headers.contentType = ContentType.html
    ..write(buffer.toString());
  await req.response.close();
}

Future<void> _reset(HttpRequest req) async {
  await _db.close();
  final f = File(_dbPath);
  if (f.existsSync()) f.deleteSync();
  _db = await _openDb(_dbPath);
  print('[RESET] BD recriada.');

  req.response
    ..statusCode = 303
    ..headers.set('location', '/')
    ..write('Redirecionando...');
  await req.response.close();
}

void _notFound(HttpRequest req) {
  req.response
    ..statusCode = 404
    ..headers.contentType = ContentType.json
    ..write(jsonEncode({'error': 'not found'}));
  req.response.close();
}

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

// ─────────────────────────────────────────────────────────────────────────────
// Base de dados
// ─────────────────────────────────────────────────────────────────────────────

Future<Database> _openDb(String path) async {
  return openDatabase(
    path,
    version: 3,
    onCreate: (db, _) async {
      await _createSchema(db);
      await _seed(db);
      print('[DB] Criada e populada: $path');
    },
    onUpgrade: (db, oldVersion, newVersion) async {
      if (oldVersion < 2) {
        await db.execute(
          'ALTER TABLE utilizadores ADD COLUMN senha_hash TEXT',
        );
        print(
            '[DB] Migrado v$oldVersion → v$newVersion: adicionado senha_hash');
      }
      if (oldVersion < 3) {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS contactos (
            id TEXT PRIMARY KEY,
            nome TEXT NOT NULL,
            email TEXT NOT NULL
          )
        ''');
        print('[DB] Migrado v$oldVersion → v3: criada tabela contactos');
      }
    },
    onOpen: (db) => print('[DB] Aberta: $path'),
  );
}

Future<void> _createSchema(Database db) async {
  await db.execute('''
    CREATE TABLE familias_ocorrencia (
      id TEXT PRIMARY KEY,
      nome TEXT NOT NULL,
      icone TEXT NOT NULL,
      cor INTEGER NOT NULL,
      ordem INTEGER NOT NULL
    )
  ''');

  await db.execute('''
    CREATE TABLE tipos_ocorrencia (
      id TEXT PRIMARY KEY,
      familia_id TEXT NOT NULL,
      nome TEXT NOT NULL,
      assunto_email TEXT NOT NULL,
      texto_email TEXT NOT NULL,
      destinatarios_json TEXT NOT NULL DEFAULT '[]',
      cc_json TEXT NOT NULL DEFAULT '[]',
      opcoes_json TEXT NOT NULL DEFAULT '[]',
      ativo INTEGER NOT NULL DEFAULT 1,
      FOREIGN KEY (familia_id) REFERENCES familias_ocorrencia(id)
    )
  ''');

  await db.execute('''
    CREATE TABLE ocorrencias (
      id TEXT PRIMARY KEY,
      numero TEXT NOT NULL UNIQUE,
      tipo_id TEXT NOT NULL,
      tipo_nome TEXT NOT NULL,
      familia_id TEXT NOT NULL,
      familia_nome TEXT NOT NULL,
      utilizador_id TEXT NOT NULL,
      assunto TEXT NOT NULL,
      texto TEXT NOT NULL,
      destinatarios_json TEXT NOT NULL DEFAULT '[]',
      cc_json TEXT NOT NULL DEFAULT '[]',
      fotos_json TEXT NOT NULL DEFAULT '[]',
      localizacao TEXT,
      estado TEXT NOT NULL DEFAULT 'pendente',
      data_criacao TEXT NOT NULL,
      data_atualizacao TEXT NOT NULL,
      notas TEXT,
      data_envio TEXT
    )
  ''');

  await db.execute('''
    CREATE TABLE utilizadores (
      id TEXT PRIMARY KEY,
      nome TEXT NOT NULL,
      email TEXT NOT NULL,
      ativo INTEGER NOT NULL DEFAULT 1,
      data_criacao TEXT NOT NULL,
      senha_hash TEXT
    )
  ''');

  await db.execute('''
    CREATE TABLE configuracoes (
      chave TEXT PRIMARY KEY,
      valor TEXT
    )
  ''');

  await db.execute('''
    CREATE TABLE contactos (
      id TEXT PRIMARY KEY,
      nome TEXT NOT NULL,
      email TEXT NOT NULL
    )
  ''');
}

Future<void> _seed(Database db) async {
  const uuid = Uuid();
  final now = DateTime.now().toIso8601String();

  // Famílias
  final familias = <String, Map<String, dynamic>>{
    'iluminacao': {
      'id': uuid.v4(),
      'nome': 'Iluminação Pública',
      'icone': 'lightbulb',
      'cor': 0xFFFF8F00,
      'ordem': 1,
    },
    'aguas': {
      'id': uuid.v4(),
      'nome': "Água e Saneamento",
      'icone': 'water',
      'cor': 0xFF1E88E5,
      'ordem': 2,
    },
    'sinalizacao': {
      'id': uuid.v4(),
      'nome': 'Sinalização',
      'icone': 'warning',
      'cor': 0xFFE65100,
      'ordem': 3,
    },
    'vias': {
      'id': uuid.v4(),
      'nome': 'Via pública e passeios',
      'icone': 'road',
      'cor': 0xFF6D4C41,
      'ordem': 4,
    },
    'verdes': {
      'id': uuid.v4(),
      'nome': 'Resíduos e contentores',
      'icone': 'park',
      'cor': 0xFF2E7D32,
      'ordem': 5,
    },
    'viaturas': {
      'id': uuid.v4(),
      'nome': 'Viaturas Abandonadas',
      'icone': 'car',
      'cor': 0xFFC62828,
      'ordem': 6,
    },
    'toponimia': {
      'id': uuid.v4(),
      'nome': 'Toponímia',
      'icone': 'sign',
      'cor': 0xFF5E35B1,
      'ordem': 7,
    },
  };

  for (final f in familias.values) {
    await db.insert('familias_ocorrencia', f);
  }

  // Tipos
  final tipos = <Map<String, dynamic>>[
    {
      'id': uuid.v4(),
      'familia_id': familias['iluminacao']!['id'],
      'nome': 'Poste sem iluminação',
      'assunto_email': 'Comunicação de poste sem iluminação ',
      'texto_email':
          'Venho por este meio informar que se verifica uma situação de poste sem iluminação pública na freguesia de Amiais de Baixo.\n\nLocalização:\n\n[LOCALIZACAO]\n\nSolicita-se, com a maior brevidade possível, a verificação e reposição do normal funcionamento da iluminação pública no(s) local(is) referido(s).\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['iluminacao']!['id'],
      'nome': 'Avaria de iluminação de uma rua',
      'assunto_email': 'Ausência de iluminação pública em via da freguesia',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio reportar uma avaria na iluminação pública na freguesia de Amiais de Baixo.\nA referida via dispõe de iluminação pública, encontrando-se, no entanto, atualmente sem funcionamento, o que compromete as condições de segurança,  no período noturno.\n\nPara melhor identificação do local, segue o respetivo enquadramento:\n[LOCALIZACAO]\n\nSolicitamos, assim, a vossa intervenção para reposição do normal funcionamento da iluminação pública com a maior brevidade possível.\n\nFicamos a aguardar o vosso parecer, se possível com indicação de previsão para resolução.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['iluminacao']!['id'],
      'nome': 'Rua que nunca teve iluminação',
      'assunto_email':
          'Pedido de instalação de iluminação pública em via da freguesia',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio solicitar a vossa melhor atenção para a necessidade de instalação de iluminação pública numa via da freguesia de Amiais de Baixo que, até à data, nunca foi contemplada com este tipo de infraestrutura.\n\nA referida rua encontra-se atualmente sem qualquer ponto de luz, permanecendo completamente às escuras durante o período noturno, o que levanta preocupações ao nível da segurança dos habitantes, circulação rodoviária e qualidade de vida dos residentes.\n\nLocalização:\n[LOCALIZACAO]\n\nImporta referir que esta é uma situação que se arrasta há vários anos e que tem vindo a ser motivo de preocupação por parte da população local, tratando-se de uma necessidade básica que importa colmatar.\n\nNeste sentido, solicita-se a avaliação técnica do local e a inclusão desta intervenção em futura programação de investimentos, de forma a garantir condições mínimas de segurança e equidade no acesso a serviços essenciais.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['iluminacao']!['id'],
      'nome': 'Substituição de luminária para LED',
      'assunto_email':
          'Pedido de substituição de iluminação pública por tecnologia LED',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio solicitar a vossa atenção para a necessidade de substituição da atual iluminação pública por tecnologia LED na localização apresentada da freguesia de Amiais de Baixo.\n\nA iluminação existente, para além de apresentar níveis de eficiência reduzidos, não assegura, em vários pontos, as condições adequadas de visibilidade e segurança durante o período noturno.\n\nA adoção de luminárias LED permitirá não só uma melhoria significativa da qualidade da iluminação, como também uma redução dos consumos energéticos e dos custos de manutenção, alinhando-se com as boas práticas de eficiência energética e sustentabilidade ambiental.\n\nLocalização:\n[LOCALIZACAO]\n\nFace ao exposto, solicita-se a avaliação técnica da situação e a consideração desta intervenção em futura programação de investimentos.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['iluminacao']!['id'],
      'nome': 'Deslocar poste ',
      'assunto_email':
          'Pedido de deslocação de poste de telecomunicações / iluminação pública',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio solicitar a vossa atenção para a necessidade de deslocação de um poste de telecomunicações / iluminação pública existente na freguesia de Amiais de Baixo.\n\nO referido poste encontra-se implantado num local que interfere com a normal utilização do espaço, nomeadamente [OPTIONS1].\n\nEsta situação condiciona a funcionalidade e segurança do local, não sendo adequada face às necessidades atuais.\n\nLocalização:\n[LOCALIZACAO]\n\nFace ao exposto, solicita-se a avaliação técnica da situação e a análise da viabilidade de deslocação do referido poste para um local mais adequado.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json':
          '[{"placeholder":"[OPTIONS1]","label":"Tipo de interferência","choices":["circulação pedonal","acesso a propriedade","circulação rodoviária","entrada de viaturas","execução de obra"]}]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['aguas']!['id'],
      'nome': 'Rotura agua',
      'assunto_email': 'Comunicação de rotura de água na via pública',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio informar da existência de uma rotura de água na via pública na freguesia de Amiais de Baixo.\n\nA situação em causa está a provocar derrame contínuo de água, podendo originar danos no pavimento, desperdício significativo de água e eventuais riscos para a circulação de peões e viaturas.\n\nLocalização:\n[LOCALIZACAO]\n\nFace à urgência da situação, solicita-se a deslocação de uma equipa técnica para verificação e resolução da ocorrência com a maior brevidade possível.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['aguas']!['id'],
      'nome': 'Tampa de esgoto danificada ou ausente',
      'assunto_email':
          'Tampa de saneamento ausente/danificada – situação de perigo',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio informar da existência de uma tampa de acesso à rede de saneamento que se encontra ausente/danificada na freguesia de Amiais de Baixo.\n\nA situação em causa representa um elevado risco para a segurança de peões e viaturas, podendo originar acidentes, bem como problemas de salubridade devido à eventual libertação de odores.\n\nLocalização:\n[LOCALIZACAO]\n\nFace à gravidade da situação, solicita-se a intervenção urgente para reposição/substituição da tampa, garantindo as devidas condições de segurança no local.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['vias']!['id'],
      'nome': 'Abatimento passeio',
      'assunto_email':
          'Abatimento de passeio – possível anomalia em infraestruturas subterrâneas',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio informar da existência de um abatimento de passeio na freguesia de Amiais de Baixo.\n\nA zona em causa apresenta cedência do pavimento, existindo indícios de que o abatimento possa estar relacionado com infraestruturas subterrâneas, nomeadamente rede de saneamento ou abastecimento de água.\n\nEsta situação representa um risco para a segurança de peões, podendo agravar-se caso não seja intervencionada atempadamente.\n\nLocalização:\n[LOCALIZACAO]\n\nFace ao exposto, solicita-se a verificação técnica da situação e a sua resolução com a maior brevidade possível.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['vias']!['id'],
      'nome': 'Abatimento via Publica',
      'assunto_email':
          'Abatimento de via pública – possível anomalia em infraestruturas subterrâneas',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio informar da existência de um abatimento na faixa de rodagem (estrada) na freguesia de Amiais de Baixo.\n\nA zona em causa apresenta cedência do pavimento, existindo indícios de que o problema possa estar relacionado com infraestruturas subterrâneas, nomeadamente rede de saneamento ou abastecimento de água.\n\nEsta situação representa um risco para a circulação rodoviária, podendo provocar danos em viaturas e colocar em causa a segurança de pessoas, com tendência a agravamento caso não seja intervencionada atempadamente.\n\nLocalização:\n[LOCALIZACAO]\n\nFace ao exposto, solicita-se a verificação técnica urgente da situação, bem como a sua rápida resolução.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['sinalizacao']!['id'],
      'nome': 'Sinalização danificada',
      'assunto_email':
          'Sinalização rodoviária danificada / com fraca visibilidade',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio informar da existência de sinalização rodoviária danificada e/ou com fraca visibilidade na freguesia de Amiais de Baixo.\n\nA situação em causa compromete a correta perceção das regras de trânsito por parte dos utilizadores da via, podendo originar situações de perigo para a circulação rodoviária e pedonal.\n\nEm alguns casos, a sinalização encontra-se degradada, deslocada ou com visibilidade reduzida, não cumprindo adequadamente a sua função.\n\nLocalização:\n[LOCALIZACAO]\n\nFace ao exposto, solicita-se a verificação da situação e a respetiva reparação, substituição ou reposição da sinalização, com a maior brevidade possível.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['sinalizacao']!['id'],
      'nome': 'Sinalização ausente',
      'assunto_email': 'Ausência de sinalização rodoviária por desaparecimento',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio informar da ausência de sinalização rodoviária na freguesia de Amiais de Baixo, resultante do desaparecimento de sinal anteriormente existente no local.\n\nA falta desta sinalização compromete a segurança da circulação rodoviária e pedonal, uma vez que os condutores deixam de dispor da informação necessária para uma condução segura e adequada.\n\nLocalização:\n[LOCALIZACAO]\n\nAtendendo à importância da sinalização em causa, solicita-se a sua reposição com a maior brevidade possível.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['sinalizacao']!['id'],
      'nome': 'Falta de sinalização',
      'assunto_email':
          'Pedido de instalação de sinalização rodoviária em local sem sinalização',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio dar conhecimento da ausência de sinalização rodoviária num determinado local da freguesia de Amiais de Baixo, onde, face às características da via e à dinâmica de circulação, se considera necessária a sua implementação.\n\nA inexistência de sinalização adequada neste local pode gerar dúvidas na circulação, conflitos entre condutores e situações de risco, não estando devidamente asseguradas as condições de segurança rodoviária.\n\n[OPTIONS1]\n\nLocalização:\n[LOCALIZACAO]\n\nAtendendo ao exposto, solicita-se a avaliação técnica da situação e a eventual instalação de sinalização adequada (vertical e/ou horizontal), de forma a garantir uma circulação mais segura e organizada.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json':
          '[{"placeholder":"[OPTIONS1]","label":"Tipo de sinalização necessária","choices":["Sinalização vertical (sinais de trânsito)","Sinalização horizontal (marcas no pavimento)","Sinalização vertical e horizontal"]}]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['verdes']!['id'],
      'nome': 'Contentor Ardeu',
      'assunto_email':
          'Comunicação de contentor de resíduos danificado por incêndio',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio informar que ardeu um contentor do lixo indeferenciado encontrando-se totalmente inutilizado.\n\nAtendendo ao facto de se tratar de um ponto de deposição utilizado diariamente pela população, e considerando os riscos para a saúde pública, higiene e segurança, solicita-se a reposição urgente do contentor, de forma a evitar a acumulação de resíduos no local.\nLocalização:\n[LOCALIZACAO]\n\nDada a urgência da situação, agradecia a melhor atenção e celeridade possível na resolução deste assunto.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['verdes']!['id'],
      'nome': 'Contentor Danificado',
      'assunto_email':
          'Contentor de resíduos indiferênciados danificado – pedido de reparação/substituição',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio informar que um contentor de resíduos indiferenciados se encontra danificado na freguesia de Amiais de Baixo.\n\nA situação em causa compromete a correta deposição de resíduos, podendo originar constrangimentos à população e afetar as condições de higiene e salubridade no local.\n\nLocalização:\n[LOCALIZACAO]\n\nFace ao exposto, solicita-se a verificação da situação e a reparação ou substituição do contentor, conforme se considere mais adequado, com a maior brevidade possível.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['verdes']!['id'],
      'nome': 'Contentor Desaparecido',
      'assunto_email':
          'Ausência de contentor de resíduos – necessidade de reposição',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio informar da ausência de contentor de resíduos urbanos na freguesia de Amiais de Baixo, tendo o mesmo deixado de se encontrar no local onde habitualmente estava instalado.\n\nA inexistência deste equipamento está a causar constrangimentos à população, comprometendo a correta deposição de resíduos e podendo originar acumulação de lixo no espaço público.\n\nLocalização:\n[LOCALIZACAO]\n\nFace ao exposto, solicita-se a reposição do contentor com a maior brevidade possível, de forma a garantir o normal funcionamento do serviço.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['verdes']!['id'],
      'nome': 'Falta de contentor neste local',
      'assunto_email':
          'Pedido de colocação de contentor de resíduos indiferênciados',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio solicitar o reforço da recolha de resíduos, nomeadamente através da colocação de um contentor de lixo no local indicado no link abaixo.\n\nAtualmente, nesse ponto não existe qualquer contentor para resíduos indiferênciados.\nEsta ausência tem levado, de forma recorrente, a que os munícipes depositem o lixo no chão nos contentores mais proximos, criando problemas de insalubridade, degradação do espaço público e má imagem da localidade.\nA colocação de um contentor no referido local permitiria resolver esta situação de forma simples e eficaz, promovendo melhores condições de higiene e incentivando comportamentos adequados por parte da população.\nLocalização:\n[LOCALIZACAO]\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['verdes']!['id'],
      'nome': 'Recolha de monos',
      'assunto_email': 'Pedido de recolha de resíduos volumosos (monos)',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio solicitar a recolha de resíduos volumosos (monos) existentes na freguesia de Amiais de Baixo.\n\nEncontra-se depositado no local indicado um conjunto de resíduos de grandes dimensões, cuja permanência no espaço público compromete as condições de limpeza, salubridade e imagem urbana.\n\nLocalização:\n[LOCALIZACAO]\n\nFace ao exposto, solicita-se a recolha dos referidos resíduos com a maior brevidade possível.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['viaturas']!['id'],
      'nome': 'Viatura abandonada',
      'assunto_email':
          'Comunicação de viatura(s) aparentemente abandonada(s) na via pública',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio informar da existência de uma viatura aparentemente abandonadas na via pública, na freguesia de Amiais de Baixo.\n\nA viatura em causa apresentam sinais evidentes de abandono, tais como degradação, pneus vazios, acumulação de sujidade (ajustar conforme o caso), encontrando-se estacionadas há um período prolongado no mesmo local.\n\nEsta situação ocupa indevidamente o espaço público, podendo ainda representar um risco para a segurança e salubridade.\n\nLocalização:\n[LOCALIZACAO]\n\nFace ao exposto, solicita-se a verificação da situação e o desencadeamento dos procedimentos legais adequados, nomeadamente a eventual notificação dos proprietários e remoção das viaturas, caso se confirme o abandono.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['toponimia']!['id'],
      'nome': 'Toponímia com mà visibilidade',
      'assunto_email': 'Placa de toponímia com fraca visibilidade',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio informar que existe uma placa de toponímia com fraca visibilidade na freguesia de Amiais de Baixo.\n\nA referida placa encontra-se em condições que dificultam a sua leitura e identificação, nomeadamente devido a desgaste, não cumprindo adequadamente a sua função de identificação do arruamento.\n\nEsta situação pode causar dificuldades na orientação, nomeadamente para residentes, visitantes e serviços de emergência.\n\nLocalização:\n[LOCALIZACAO]\n\nFace ao exposto, solicita-se a verificação da situação e a respetiva reposicionamento ou substituição da placa, conforme se considere necessário.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['toponimia']!['id'],
      'nome': 'Toponímia ausente',
      'assunto_email': 'Ausência de placa de toponímia',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio informar da ausência de placa de toponímia num arruamento da freguesia de Amiais de Baixo.\n\nA inexistência de identificação da via dificulta a orientação no local, causando constrangimentos a residentes, visitantes e serviços, nomeadamente de emergência e distribuição.\n\nLocalização:\n[LOCALIZACAO]\n\nFace ao exposto, solicita-se a colocação da respetiva placa de identificação, de forma a garantir a correta sinalização do arruamento.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
    {
      'id': uuid.v4(),
      'familia_id': familias['toponimia']!['id'],
      'nome': 'Toponímia com nome errado',
      'assunto_email': 'Placa de toponímia com designação incorreta',
      'texto_email':
          'Exmos. Senhores,\n\nVenho por este meio informar que existe uma placa de toponímia com designação incorreta na freguesia de Amiais de Baixo.\n\nA placa em causa apresenta um nome que não corresponde à designação oficial do arruamento, o que pode originar confusão na identificação da via e constrangimentos para residentes, visitantes, serviços de emergência e distribuição.\n\nLocalização:\n[LOCALIZACAO]\n\nFace ao exposto, solicita-se a verificação da situação e a respetiva correção/substituição da placa, de acordo com a designação oficial do arruamento.\n\nCom os melhores cumprimentos,\n[NOME]',
      'destinatarios_json': '[]',
      'cc_json': '[]',
      'opcoes_json': '[]',
      'ativo': 1,
    },
  ];

  for (final t in tipos) {
    await db.insert('tipos_ocorrencia', t);
  }

  // Utilizadores
  const id1 = 'teste1-0000-0000-0000-000000000001';
  const id2 = 'teste2-0000-0000-0000-000000000002';

  await db.insert('utilizadores', {
    'id': id1,
    'nome': 'Teste 1',
    'email': 'informatica@alu-m.net',
    'ativo': 1,
    'data_criacao': now,
  });
  await db.insert('utilizadores', {
    'id': id2,
    'nome': 'Teste 2',
    'email': 'informatica@alu-m.net',
    'ativo': 1,
    'data_criacao': now,
  });

  await db.insert('configuracoes', {
    'chave': 'utilizador_atual_id',
    'valor': id1,
  });

  print(
      '[DB] Seed completo: ${familias.length} famílias, ${tipos.length} tipos, 2 utilizadores, 1 ocorrência de exemplo.');
}
