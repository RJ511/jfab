class Contato {
  final String id;
  final String nome;
  final String email;

  const Contato({required this.id, required this.nome, required this.email});

  factory Contato.fromMap(Map<String, dynamic> m) => Contato(
    id: m['id'] as String,
    nome: m['nome'] as String,
    email: m['email'] as String,
  );

  Map<String, dynamic> toMap() => {'id': id, 'nome': nome, 'email': email};

  Contato copyWith({String? id, String? nome, String? email}) => Contato(
    id: id ?? this.id,
    nome: nome ?? this.nome,
    email: email ?? this.email,
  );
}
