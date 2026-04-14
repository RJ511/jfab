import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'models/contato.dart';
import 'models/familia_ocorrencia.dart';
import 'models/ocorrencia.dart';
import 'models/tipo_ocorrencia.dart';
import 'models/utilizador.dart';

/// Web implementation of DatabaseHelper.
/// Delegates all operations to the local HTTP server at localhost:8080
/// instead of using WASM-SQLite.
///
/// Override the server URL at build/run time:
///   flutter run -d chrome --dart-define=SERVER_URL=http://100.x.x.x:8080
class DatabaseHelper {
  static const _base = String.fromEnvironment(
    'SERVER_URL',
    defaultValue: 'https://alu-m.tail424d06.ts.net:8080',
  );

  static final DatabaseHelper instance = DatabaseHelper._internal();
  DatabaseHelper._internal();

  static const _headers = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  // ── HTTP helpers ───────────────────────────────────────────────────────────

  Future<dynamic> _get(String path) async {
    final resp = await http.get(Uri.parse('$_base$path'), headers: _headers);
    if (resp.statusCode != 200) {
      throw Exception('HTTP ${resp.statusCode} GET $path: ${resp.body}');
    }
    return jsonDecode(resp.body);
  }

  Future<dynamic> _post(String path, Map<String, dynamic> body) async {
    final resp = await http.post(
      Uri.parse('$_base$path'),
      headers: _headers,
      body: jsonEncode(body),
    );
    if (resp.statusCode != 200 && resp.statusCode != 201) {
      throw Exception('HTTP ${resp.statusCode} POST $path: ${resp.body}');
    }
    if (resp.body.isEmpty) return null;
    return jsonDecode(resp.body);
  }

  Future<void> _put(String path, Map<String, dynamic> body) async {
    final resp = await http.put(
      Uri.parse('$_base$path'),
      headers: _headers,
      body: jsonEncode(body),
    );
    if (resp.statusCode != 200 && resp.statusCode != 204) {
      throw Exception('HTTP ${resp.statusCode} PUT $path: ${resp.body}');
    }
  }

  Future<void> _delete(String path) async {
    final resp = await http.delete(Uri.parse('$_base$path'), headers: _headers);
    if (resp.statusCode != 200 && resp.statusCode != 204) {
      throw Exception('HTTP ${resp.statusCode} DELETE $path: ${resp.body}');
    }
  }

  // ── Configurações ──────────────────────────────────────────────────────────

  Future<String?> getConfiguracao(String chave) async {
    final data = await _get('/configuracoes/$chave');
    return (data as Map?)?['valor'] as String?;
  }

  Future<void> setConfiguracao(String chave, String valor) async {
    await _post('/configuracoes', {'chave': chave, 'valor': valor});
  }

  // ── Famílias ───────────────────────────────────────────────────────────────

  Future<List<FamiliaOcorrencia>> getFamilias() async {
    final list = await _get('/familias') as List;
    return list
        .map(
          (m) => FamiliaOcorrencia.fromMap(Map<String, dynamic>.from(m as Map)),
        )
        .toList();
  }

  Future<void> insertFamilia(FamiliaOcorrencia f) async {
    await _post('/familias', f.toMap());
  }

  Future<void> updateFamilia(FamiliaOcorrencia f) async {
    await _put('/familias/${f.id}', f.toMap());
  }

  Future<void> deleteFamilia(String id) async {
    await _delete('/familias/$id');
  }

  // ── Tipos ──────────────────────────────────────────────────────────────────

  Future<List<TipoOcorrencia>> getTipos({String? familiaId}) async {
    final query = familiaId != null ? '?familia_id=$familiaId' : '';
    final list = await _get('/tipos$query') as List;
    return list
        .map((m) => TipoOcorrencia.fromMap(Map<String, dynamic>.from(m as Map)))
        .toList();
  }

  Future<void> insertTipo(TipoOcorrencia t) async {
    await _post('/tipos', t.toMap());
  }

  Future<void> updateTipo(TipoOcorrencia t) async {
    await _put('/tipos/${t.id}', t.toMap());
  }

  Future<void> deleteTipo(String id) async {
    await _delete('/tipos/$id');
  }

  // ── Ocorrências ────────────────────────────────────────────────────────────

  Future<List<Ocorrencia>> getOcorrencias({
    String? utilizadorId,
    EstadoOcorrencia? estado,
    String? familiaId,
  }) async {
    final params = <String>[];
    if (utilizadorId != null) params.add('utilizador_id=$utilizadorId');
    if (estado != null) params.add('estado=${estado.name}');
    if (familiaId != null) params.add('familia_id=$familiaId');
    final query = params.isEmpty ? '' : '?${params.join('&')}';
    final list = await _get('/ocorrencias$query') as List;
    return list
        .map((m) => Ocorrencia.fromMap(Map<String, dynamic>.from(m as Map)))
        .toList();
  }

  Future<Ocorrencia?> getOcorrenciaById(String id) async {
    try {
      final data = await _get('/ocorrencias/$id');
      return Ocorrencia.fromMap(Map<String, dynamic>.from(data as Map));
    } catch (_) {
      return null;
    }
  }

  Future<Ocorrencia> insertOcorrencia(Ocorrencia o) async {
    final data = await _post('/ocorrencias', o.toMap());
    return Ocorrencia.fromMap(Map<String, dynamic>.from(data as Map));
  }

  Future<void> updateOcorrencia(Ocorrencia o) async {
    await _put('/ocorrencias/${o.id}', o.toMap());
  }

  Future<void> deleteOcorrencia(String id) async {
    await _delete('/ocorrencias/$id');
  }

  // ── Utilizadores ──────────────────────────────────────────────────────────

  Future<List<Utilizador>> getUtilizadores() async {
    final list = await _get('/utilizadores') as List;
    return list
        .map((m) => Utilizador.fromMap(Map<String, dynamic>.from(m as Map)))
        .toList();
  }

  Future<Utilizador?> getUtilizadorById(String id) async {
    try {
      final data = await _get('/utilizadores/$id');
      return Utilizador.fromMap(Map<String, dynamic>.from(data as Map));
    } catch (_) {
      return null;
    }
  }

  Future<void> insertUtilizador(Utilizador u, {String? senha}) async {
    final body = u.toMap();
    if (senha != null && senha.isNotEmpty) body['senha'] = senha;
    await _post('/utilizadores', body);
  }

  Future<void> updateUtilizador(Utilizador u, {String? novaSenha}) async {
    final body = u.toMap();
    if (novaSenha != null && novaSenha.isNotEmpty) body['senha'] = novaSenha;
    await _put('/utilizadores/${u.id}', body);
  }

  Future<void> deleteUtilizador(String id) async {
    await _delete('/utilizadores/$id');
  }

  /// Returns the server response map on success, or null on wrong password (401/404).
  Future<Map<String, dynamic>?> loginUtilizador(String id, String senha) async {
    final resp = await http.post(
      Uri.parse('$_base/auth/login'),
      headers: _headers,
      body: jsonEncode({'id': id, 'senha': senha}),
    );
    if (resp.statusCode == 401 || resp.statusCode == 404) return null;
    if (resp.statusCode != 200) {
      throw Exception('HTTP ${resp.statusCode} POST /auth/login: ${resp.body}');
    }
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  // ── Fotos ──────────────────────────────────────────────────────────────────

  /// Uploads [bytes] to the server and returns the full URL to the stored photo.
  Future<String> uploadFoto(Uint8List bytes, String ext) async {
    final data = await _post('/fotos', {
      'data': base64Encode(bytes),
      'ext': ext,
    });
    return '$_base${(data as Map)['url']}';
  }

  // ── Stats ──────────────────────────────────────────────────────────────────

  Future<Map<String, int>> getEstatisticas({String? utilizadorId}) async {
    final query = utilizadorId != null ? '?utilizador_id=$utilizadorId' : '';
    final data = await _get('/stats$query') as Map;
    return data.map((k, v) => MapEntry(k as String, (v as num).toInt()));
  }

  // ── Contactos ─────────────────────────────────────────────────────────────

  Future<List<Contato>> getContactos() async {
    final list = await _get('/contactos') as List;
    return list
        .map((m) => Contato.fromMap(Map<String, dynamic>.from(m as Map)))
        .toList();
  }

  Future<void> insertContato(Contato c) async {
    await _post('/contactos', c.toMap());
  }

  Future<void> updateContato(Contato c) async {
    await _put('/contactos/${c.id}', c.toMap());
  }

  Future<void> deleteContato(String id) async {
    await _delete('/contactos/$id');
  }
}
