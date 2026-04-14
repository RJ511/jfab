import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:uuid/uuid.dart';

import 'models/familia_ocorrencia.dart';
import 'models/tipo_ocorrencia.dart';
import 'models/ocorrencia.dart';
import 'models/utilizador.dart';

class DatabaseHelper {
  static const _dbName = 'jfab.db';
  static const _dbVersion = 2;

  static final DatabaseHelper instance = DatabaseHelper._internal();
  DatabaseHelper._internal();

  Database? _db;

  Future<Database> get database async {
    _db ??= await _initDB();
    return _db!;
  }

  Future<Database> _initDB() async {
    final path = kIsWeb ? _dbName : join(await getDatabasesPath(), _dbName);
    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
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
        data_criacao TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE configuracoes (
        chave TEXT PRIMARY KEY,
        valor TEXT
      )
    ''');

    await _seedData(db);
  }

  Future<void> _seedData(Database db) async {
    const uuid = Uuid();
    final now = DateTime.now().toIso8601String();

    // ── Famílias ────────────────────────────────────────────────────────────
    final familias = [
      {
        'id': uuid.v4(),
        'nome': 'Iluminação Pública',
        'icone': 'lightbulb',
        'cor': 0xFFFF8F00,
        'ordem': 1,
        '_key': 'iluminacao',
      },
      {
        'id': uuid.v4(),
        'nome': 'Sinalização',
        'icone': 'warning',
        'cor': 0xFFE65100,
        'ordem': 2,
        '_key': 'sinalizacao',
      },
      {
        'id': uuid.v4(),
        'nome': 'Vias Públicas',
        'icone': 'road',
        'cor': 0xFF546E7A,
        'ordem': 3,
        '_key': 'vias',
      },
      {
        'id': uuid.v4(),
        'nome': 'Espaços Verdes',
        'icone': 'park',
        'cor': 0xFF2E7D32,
        'ordem': 4,
        '_key': 'verdes',
      },
    ];

    final familiaIds = <String, String>{};
    for (final f in familias) {
      final key = f.remove('_key') as String;
      familiaIds[key] = f['id'] as String;
      await db.insert('familias_ocorrencia', f);
    }

    // ── Tipos por família ────────────────────────────────────────────────────
    final tipos = <Map<String, dynamic>>[
      // Iluminação Pública
      {
        'id': uuid.v4(),
        'familia_id': familiaIds['iluminacao'],
        'nome': 'Poste sem iluminação',
        'assunto_email': 'Avaria – Poste sem Iluminação',
        'texto_email':
            'Exmo(a). Sr(a),\n\nVenho por este meio comunicar que o poste de iluminação pública localizado em [LOCALIZAÇÃO] se encontra sem iluminação.\n\nSerá possível agendar a sua reparação com a brevidade possível?\n\nAgradeço a atenção dispensada.\n\nCom os melhores cumprimentos,',
        'destinatarios_json': '[]',
        'cc_json': '[]',
        'ativo': 1,
      },
      {
        'id': uuid.v4(),
        'familia_id': familiaIds['iluminacao'],
        'nome': 'Avaria de iluminação de uma rua',
        'assunto_email': 'Avaria – Iluminação Pública da Rua',
        'texto_email':
            'Exmo(a). Sr(a),\n\nVenho comunicar que a rua [LOCALIZAÇÃO] se encontra sem iluminação pública, prejudicando a segurança dos utentes.\n\nSolicito verificação e resolução urgente.\n\nCom os melhores cumprimentos,',
        'destinatarios_json': '[]',
        'cc_json': '[]',
        'ativo': 1,
      },
      {
        'id': uuid.v4(),
        'familia_id': familiaIds['iluminacao'],
        'nome': 'Rua que nunca teve iluminação',
        'assunto_email': 'Pedido – Instalação de Iluminação Pública',
        'texto_email':
            'Exmo(a). Sr(a),\n\nVenho por este meio solicitar a instalação de iluminação pública na rua [LOCALIZAÇÃO], que, até à presente data, nunca dispôs deste serviço.\n\nAgradeço a análise do pedido.\n\nCom os melhores cumprimentos,',
        'destinatarios_json': '[]',
        'cc_json': '[]',
        'ativo': 1,
      },
      {
        'id': uuid.v4(),
        'familia_id': familiaIds['iluminacao'],
        'nome': 'Iluminação liga/desliga irregularmente',
        'assunto_email': 'Avaria – Iluminação Irregular',
        'texto_email':
            'Exmo(a). Sr(a),\n\nVenho comunicar que a iluminação pública em [LOCALIZAÇÃO] apresenta um comportamento irregular, ligando e desligando de forma intermitente.\n\nSolicito intervenção técnica.\n\nCom os melhores cumprimentos,',
        'destinatarios_json': '[]',
        'cc_json': '[]',
        'ativo': 1,
      },
      // Sinalização
      {
        'id': uuid.v4(),
        'familia_id': familiaIds['sinalizacao'],
        'nome': 'Sinal de trânsito danificado',
        'assunto_email': 'Avaria – Sinal de Trânsito Danificado',
        'texto_email':
            'Exmo(a). Sr(a),\n\nVenho comunicar que o sinal de trânsito localizado em [LOCALIZAÇÃO] se encontra danificado, podendo constituir perigo para os utentes da via.\n\nSolicito reparação urgente.\n\nCom os melhores cumprimentos,',
        'destinatarios_json': '[]',
        'cc_json': '[]',
        'ativo': 1,
      },
      {
        'id': uuid.v4(),
        'familia_id': familiaIds['sinalizacao'],
        'nome': 'Sinal de trânsito ausente',
        'assunto_email': 'Pedido – Colocação de Sinal de Trânsito',
        'texto_email':
            'Exmo(a). Sr(a),\n\nVenho solicitar a colocação de sinalização de trânsito adequada em [LOCALIZAÇÃO].\n\nAgradeço a análise e tomada de medidas.\n\nCom os melhores cumprimentos,',
        'destinatarios_json': '[]',
        'cc_json': '[]',
        'ativo': 1,
      },
      {
        'id': uuid.v4(),
        'familia_id': familiaIds['sinalizacao'],
        'nome': 'Marcas rodoviárias apagadas',
        'assunto_email': 'Avaria – Marcas Rodoviárias Apagadas',
        'texto_email':
            'Exmo(a). Sr(a),\n\nVenho comunicar que as marcas rodoviárias em [LOCALIZAÇÃO] se encontram apagadas ou deterioradas, reduzindo a segurança da via.\n\nSolicito renovação das marcações.\n\nCom os melhores cumprimentos,',
        'destinatarios_json': '[]',
        'cc_json': '[]',
        'ativo': 1,
      },
      // Vias Públicas
      {
        'id': uuid.v4(),
        'familia_id': familiaIds['vias'],
        'nome': 'Buraco na estrada',
        'assunto_email': 'Avaria – Buraco na Via Pública',
        'texto_email':
            'Exmo(a). Sr(a),\n\nVenho comunicar a existência de um buraco na via pública em [LOCALIZAÇÃO], que representa um risco para veículos e peões.\n\nSolicito reparação urgente.\n\nCom os melhores cumprimentos,',
        'destinatarios_json': '[]',
        'cc_json': '[]',
        'ativo': 1,
      },
      {
        'id': uuid.v4(),
        'familia_id': familiaIds['vias'],
        'nome': 'Passeio danificado',
        'assunto_email': 'Avaria – Passeio Danificado',
        'texto_email':
            'Exmo(a). Sr(a),\n\nVenho comunicar que o passeio em [LOCALIZAÇÃO] se encontra danificado, constituindo risco de queda para peões, especialmente para pessoas com mobilidade reduzida.\n\nSolicito reparação.\n\nCom os melhores cumprimentos,',
        'destinatarios_json': '[]',
        'cc_json': '[]',
        'ativo': 1,
      },
      {
        'id': uuid.v4(),
        'familia_id': familiaIds['vias'],
        'nome': 'Sumidouro entupido',
        'assunto_email': 'Avaria – Sumidouro Entupido',
        'texto_email':
            'Exmo(a). Sr(a),\n\nVenho comunicar que o sumidouro/grelha de escoamento localizado em [LOCALIZAÇÃO] se encontra entupido, causando acumulação de água na via.\n\nSolicito limpeza e desobstrução.\n\nCom os melhores cumprimentos,',
        'destinatarios_json': '[]',
        'cc_json': '[]',
        'ativo': 1,
      },
      // Espaços Verdes
      {
        'id': uuid.v4(),
        'familia_id': familiaIds['verdes'],
        'nome': 'Árvore em risco de queda',
        'assunto_email': 'Urgente – Árvore em Risco de Queda',
        'texto_email':
            'Exmo(a). Sr(a),\n\nVenho alertar que existe uma árvore em [LOCALIZAÇÃO] com sinais evidentes de instabilidade e risco de queda, representando perigo para pessoas e propriedades.\n\nSolicito intervenção urgente.\n\nCom os melhores cumprimentos,',
        'destinatarios_json': '[]',
        'cc_json': '[]',
        'ativo': 1,
      },
      {
        'id': uuid.v4(),
        'familia_id': familiaIds['verdes'],
        'nome': 'Limpeza de mato/vegetação',
        'assunto_email': 'Pedido – Limpeza de Mato e Vegetação',
        'texto_email':
            'Exmo(a). Sr(a),\n\nVenho solicitar a limpeza de mato e vegetação excessiva em [LOCALIZAÇÃO], que compromete a segurança e a salubridade do espaço público.\n\nAgradeço a intervenção.\n\nCom os melhores cumprimentos,',
        'destinatarios_json': '[]',
        'cc_json': '[]',
        'ativo': 1,
      },
      {
        'id': uuid.v4(),
        'familia_id': familiaIds['verdes'],
        'nome': 'Sistema de rega inoperacional',
        'assunto_email': 'Avaria – Sistema de Rega Inoperacional',
        'texto_email':
            'Exmo(a). Sr(a),\n\nVenho comunicar que o sistema de rega do espaço verde em [LOCALIZAÇÃO] se encontra avariado, colocando em risco a vegetação existente.\n\nSolicito reparação.\n\nCom os melhores cumprimentos,',
        'destinatarios_json': '[]',
        'cc_json': '[]',
        'ativo': 1,
      },
    ];

    for (final t in tipos) {
      await db.insert('tipos_ocorrencia', t);
    }

    // ── Utilizadores de teste ─────────────────────────────────────────────────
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
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Substituir utilizadores antigos pelos utilizadores de teste
      await db.delete('utilizadores');
      final now = DateTime.now().toIso8601String();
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
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  // ── Configurações ──────────────────────────────────────────────────────────

  Future<String?> getConfiguracao(String chave) async {
    final db = await database;
    final rows = await db.query(
      'configuracoes',
      where: 'chave = ?',
      whereArgs: [chave],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['valor'] as String?;
  }

  Future<void> setConfiguracao(String chave, String valor) async {
    final db = await database;
    await db.insert('configuracoes', {
      'chave': chave,
      'valor': valor,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ── Famílias ───────────────────────────────────────────────────────────────

  Future<List<FamiliaOcorrencia>> getFamilias() async {
    final db = await database;
    final rows = await db.query('familias_ocorrencia', orderBy: 'ordem ASC');
    return rows.map(FamiliaOcorrencia.fromMap).toList();
  }

  Future<void> insertFamilia(FamiliaOcorrencia f) async {
    final db = await database;
    await db.insert('familias_ocorrencia', f.toMap());
  }

  Future<void> updateFamilia(FamiliaOcorrencia f) async {
    final db = await database;
    await db.update(
      'familias_ocorrencia',
      f.toMap(),
      where: 'id = ?',
      whereArgs: [f.id],
    );
  }

  Future<void> deleteFamilia(String id) async {
    final db = await database;
    await db.delete(
      'tipos_ocorrencia',
      where: 'familia_id = ?',
      whereArgs: [id],
    );
    await db.delete('familias_ocorrencia', where: 'id = ?', whereArgs: [id]);
  }

  // ── Tipos ──────────────────────────────────────────────────────────────────

  Future<List<TipoOcorrencia>> getTipos({String? familiaId}) async {
    final db = await database;
    final rows = await db.query(
      'tipos_ocorrencia',
      where: familiaId != null ? 'familia_id = ?' : null,
      whereArgs: familiaId != null ? [familiaId] : null,
      orderBy: 'nome ASC',
    );
    return rows.map(TipoOcorrencia.fromMap).toList();
  }

  Future<void> insertTipo(TipoOcorrencia t) async {
    final db = await database;
    await db.insert('tipos_ocorrencia', t.toMap());
  }

  Future<void> updateTipo(TipoOcorrencia t) async {
    final db = await database;
    await db.update(
      'tipos_ocorrencia',
      t.toMap(),
      where: 'id = ?',
      whereArgs: [t.id],
    );
  }

  Future<void> deleteTipo(String id) async {
    final db = await database;
    await db.delete('tipos_ocorrencia', where: 'id = ?', whereArgs: [id]);
  }

  // ── Ocorrências ────────────────────────────────────────────────────────────

  Future<List<Ocorrencia>> getOcorrencias({
    String? utilizadorId,
    EstadoOcorrencia? estado,
    String? familiaId,
  }) async {
    final db = await database;
    final conditions = <String>[];
    final args = <dynamic>[];
    if (utilizadorId != null) {
      conditions.add('utilizador_id = ?');
      args.add(utilizadorId);
    }
    if (estado != null) {
      conditions.add('estado = ?');
      args.add(estado.name);
    }
    if (familiaId != null) {
      conditions.add('familia_id = ?');
      args.add(familiaId);
    }
    final rows = await db.query(
      'ocorrencias',
      where: conditions.isEmpty ? null : conditions.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'data_criacao DESC',
    );
    return rows.map(Ocorrencia.fromMap).toList();
  }

  Future<Ocorrencia?> getOcorrenciaById(String id) async {
    final db = await database;
    final rows = await db.query(
      'ocorrencias',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : Ocorrencia.fromMap(rows.first);
  }

  Future<String> _gerarNumero() async {
    final db = await database;
    final year = DateTime.now().year;
    final count =
        Sqflite.firstIntValue(
          await db.rawQuery(
            "SELECT COUNT(*) FROM ocorrencias WHERE numero LIKE 'OC-$year-%'",
          ),
        ) ??
        0;
    return 'OC-$year-${(count + 1).toString().padLeft(3, '0')}';
  }

  Future<Ocorrencia> insertOcorrencia(Ocorrencia o) async {
    final db = await database;
    final numero = await _gerarNumero();
    final ocorrencia = o.copyWith(numero: numero);
    await db.insert('ocorrencias', ocorrencia.toMap());
    return ocorrencia;
  }

  Future<void> updateOcorrencia(Ocorrencia o) async {
    final db = await database;
    await db.update(
      'ocorrencias',
      o.toMap(),
      where: 'id = ?',
      whereArgs: [o.id],
    );
  }

  Future<void> deleteOcorrencia(String id) async {
    final db = await database;
    await db.delete('ocorrencias', where: 'id = ?', whereArgs: [id]);
  }

  // ── Utilizadores ──────────────────────────────────────────────────────────

  Future<List<Utilizador>> getUtilizadores() async {
    final db = await database;
    final rows = await db.query('utilizadores', orderBy: 'nome ASC');
    return rows.map(Utilizador.fromMap).toList();
  }

  Future<Utilizador?> getUtilizadorById(String id) async {
    final db = await database;
    final rows = await db.query(
      'utilizadores',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : Utilizador.fromMap(rows.first);
  }

  Future<void> insertUtilizador(Utilizador u) async {
    final db = await database;
    await db.insert('utilizadores', u.toMap());
  }

  Future<void> updateUtilizador(Utilizador u) async {
    final db = await database;
    await db.update(
      'utilizadores',
      u.toMap(),
      where: 'id = ?',
      whereArgs: [u.id],
    );
  }

  Future<void> deleteUtilizador(String id) async {
    final db = await database;
    await db.delete('utilizadores', where: 'id = ?', whereArgs: [id]);
  }

  // ── Stats ──────────────────────────────────────────────────────────────────

  Future<Map<String, int>> getEstatisticas({String? utilizadorId}) async {
    final db = await database;
    final where = utilizadorId != null ? 'WHERE utilizador_id = ?' : '';
    final args = utilizadorId != null ? [utilizadorId] : [];
    final rows = await db.rawQuery(
      'SELECT estado, COUNT(*) as total FROM ocorrencias $where GROUP BY estado',
      args,
    );
    final result = <String, int>{};
    for (final row in rows) {
      result[row['estado'] as String] = row['total'] as int;
    }
    return result;
  }
}
