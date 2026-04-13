class FamiliaOcorrencia {
  final String id;
  final String nome;
  final String icone;
  final int cor;
  final int ordem;

  const FamiliaOcorrencia({
    required this.id,
    required this.nome,
    required this.icone,
    required this.cor,
    required this.ordem,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'nome': nome,
    'icone': icone,
    'cor': cor,
    'ordem': ordem,
  };

  factory FamiliaOcorrencia.fromMap(Map<String, dynamic> map) =>
      FamiliaOcorrencia(
        id: map['id'] as String,
        nome: map['nome'] as String,
        icone: map['icone'] as String,
        cor: map['cor'] as int,
        ordem: map['ordem'] as int,
      );

  FamiliaOcorrencia copyWith({
    String? id,
    String? nome,
    String? icone,
    int? cor,
    int? ordem,
  }) => FamiliaOcorrencia(
    id: id ?? this.id,
    nome: nome ?? this.nome,
    icone: icone ?? this.icone,
    cor: cor ?? this.cor,
    ordem: ordem ?? this.ordem,
  );
}
