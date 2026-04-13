class Utilizador {
  final String id;
  final String nome;
  final String email;
  final bool ativo;
  final DateTime dataCriacao;

  /// Whether the user has a password set (server-provided; not stored in DB).
  final bool temSenha;

  const Utilizador({
    required this.id,
    required this.nome,
    required this.email,
    this.ativo = true,
    required this.dataCriacao,
    this.temSenha = true,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'nome': nome,
    'email': email,
    'ativo': ativo ? 1 : 0,
    'data_criacao': dataCriacao.toIso8601String(),
  };

  factory Utilizador.fromMap(Map<String, dynamic> map) => Utilizador(
    id: map['id'] as String,
    nome: map['nome'] as String,
    email: map['email'] as String,
    ativo: (map['ativo'] as int? ?? 1) == 1,
    dataCriacao: DateTime.parse(map['data_criacao'] as String),
    temSenha: (map['tem_senha'] as bool?) ?? true,
  );

  Utilizador copyWith({
    String? id,
    String? nome,
    String? email,
    bool? ativo,
    DateTime? dataCriacao,
    bool? temSenha,
  }) => Utilizador(
    id: id ?? this.id,
    nome: nome ?? this.nome,
    email: email ?? this.email,
    ativo: ativo ?? this.ativo,
    dataCriacao: dataCriacao ?? this.dataCriacao,
    temSenha: temSenha ?? this.temSenha,
  );
}
