import 'dart:convert';

enum EstadoOcorrencia {
  pendente,
  enviada,
  emProgresso,
  resolvida,
  fechada;

  String get label {
    switch (this) {
      case EstadoOcorrencia.pendente:
        return 'Pendente';
      case EstadoOcorrencia.enviada:
        return 'Enviada';
      case EstadoOcorrencia.emProgresso:
        return 'Em Progresso';
      case EstadoOcorrencia.resolvida:
        return 'Resolvida';
      case EstadoOcorrencia.fechada:
        return 'Fechada';
    }
  }

  static EstadoOcorrencia fromString(String value) {
    return EstadoOcorrencia.values.firstWhere(
      (e) => e.name == value,
      orElse: () => EstadoOcorrencia.pendente,
    );
  }
}

class Ocorrencia {
  final String id;
  final String numero;
  final String tipoId;
  final String tipoNome;
  final String familiaId;
  final String familiaNome;
  final String utilizadorId;
  final String assunto;
  final String texto;
  final List<String> destinatarios;
  final List<String> cc;
  final List<String> fotos;
  final String? localizacao;
  final EstadoOcorrencia estado;
  final DateTime dataCriacao;
  final DateTime dataAtualizacao;
  final String? notas;
  final DateTime? dataEnvio;

  const Ocorrencia({
    required this.id,
    required this.numero,
    required this.tipoId,
    required this.tipoNome,
    required this.familiaId,
    required this.familiaNome,
    required this.utilizadorId,
    required this.assunto,
    required this.texto,
    required this.destinatarios,
    required this.cc,
    required this.fotos,
    this.localizacao,
    required this.estado,
    required this.dataCriacao,
    required this.dataAtualizacao,
    this.notas,
    this.dataEnvio,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'numero': numero,
    'tipo_id': tipoId,
    'tipo_nome': tipoNome,
    'familia_id': familiaId,
    'familia_nome': familiaNome,
    'utilizador_id': utilizadorId,
    'assunto': assunto,
    'texto': texto,
    'destinatarios_json': jsonEncode(destinatarios),
    'cc_json': jsonEncode(cc),
    'fotos_json': jsonEncode(fotos),
    'localizacao': localizacao,
    'estado': estado.name,
    'data_criacao': dataCriacao.toIso8601String(),
    'data_atualizacao': dataAtualizacao.toIso8601String(),
    'notas': notas,
    'data_envio': dataEnvio?.toIso8601String(),
  };

  factory Ocorrencia.fromMap(Map<String, dynamic> map) => Ocorrencia(
    id: map['id'] as String,
    numero: map['numero'] as String,
    tipoId: map['tipo_id'] as String,
    tipoNome: map['tipo_nome'] as String,
    familiaId: map['familia_id'] as String,
    familiaNome: map['familia_nome'] as String,
    utilizadorId: map['utilizador_id'] as String,
    assunto: map['assunto'] as String,
    texto: map['texto'] as String,
    destinatarios: List<String>.from(
      jsonDecode(map['destinatarios_json'] as String? ?? '[]'),
    ),
    cc: List<String>.from(jsonDecode(map['cc_json'] as String? ?? '[]')),
    fotos: List<String>.from(jsonDecode(map['fotos_json'] as String? ?? '[]')),
    localizacao: map['localizacao'] as String?,
    estado: EstadoOcorrencia.fromString(map['estado'] as String? ?? 'pendente'),
    dataCriacao: DateTime.parse(map['data_criacao'] as String),
    dataAtualizacao: DateTime.parse(map['data_atualizacao'] as String),
    notas: map['notas'] as String?,
    dataEnvio: map['data_envio'] != null
        ? DateTime.parse(map['data_envio'] as String)
        : null,
  );

  Ocorrencia copyWith({
    String? id,
    String? numero,
    String? tipoId,
    String? tipoNome,
    String? familiaId,
    String? familiaNome,
    String? utilizadorId,
    String? assunto,
    String? texto,
    List<String>? destinatarios,
    List<String>? cc,
    List<String>? fotos,
    String? localizacao,
    EstadoOcorrencia? estado,
    DateTime? dataCriacao,
    DateTime? dataAtualizacao,
    String? notas,
    DateTime? dataEnvio,
  }) => Ocorrencia(
    id: id ?? this.id,
    numero: numero ?? this.numero,
    tipoId: tipoId ?? this.tipoId,
    tipoNome: tipoNome ?? this.tipoNome,
    familiaId: familiaId ?? this.familiaId,
    familiaNome: familiaNome ?? this.familiaNome,
    utilizadorId: utilizadorId ?? this.utilizadorId,
    assunto: assunto ?? this.assunto,
    texto: texto ?? this.texto,
    destinatarios: destinatarios ?? this.destinatarios,
    cc: cc ?? this.cc,
    fotos: fotos ?? this.fotos,
    localizacao: localizacao ?? this.localizacao,
    estado: estado ?? this.estado,
    dataCriacao: dataCriacao ?? this.dataCriacao,
    dataAtualizacao: dataAtualizacao ?? this.dataAtualizacao,
    notas: notas ?? this.notas,
    dataEnvio: dataEnvio ?? this.dataEnvio,
  );
}
