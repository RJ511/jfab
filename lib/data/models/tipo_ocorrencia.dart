import 'dart:convert';

/// Defines a selectable option group embedded in an email template.
/// The [placeholder] (e.g. `[OPTIONS1]`) is replaced by the user's choice
/// before the email is sent.
class OpcaoTipo {
  final String placeholder; // e.g. "[OPTIONS1]"
  final String label; // shown to the user
  final List<String> choices;

  const OpcaoTipo({
    required this.placeholder,
    required this.label,
    required this.choices,
  });

  Map<String, dynamic> toMap() => {
    'placeholder': placeholder,
    'label': label,
    'choices': choices,
  };

  factory OpcaoTipo.fromMap(Map<String, dynamic> m) => OpcaoTipo(
    placeholder: m['placeholder'] as String,
    label: m['label'] as String,
    choices: List<String>.from(m['choices'] as List),
  );
}

class TipoOcorrencia {
  final String id;
  final String familiaId;
  final String nome;
  final String assuntoEmail;
  final String textoEmail;
  final List<String> destinatariosDefault;
  final List<String> ccDefault;
  final bool ativo;
  final List<OpcaoTipo> opcoes;

  const TipoOcorrencia({
    required this.id,
    required this.familiaId,
    required this.nome,
    required this.assuntoEmail,
    required this.textoEmail,
    required this.destinatariosDefault,
    required this.ccDefault,
    this.ativo = true,
    this.opcoes = const [],
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'familia_id': familiaId,
    'nome': nome,
    'assunto_email': assuntoEmail,
    'texto_email': textoEmail,
    'destinatarios_json': jsonEncode(destinatariosDefault),
    'cc_json': jsonEncode(ccDefault),
    'ativo': ativo ? 1 : 0,
    'opcoes_json': jsonEncode(opcoes.map((o) => o.toMap()).toList()),
  };

  factory TipoOcorrencia.fromMap(Map<String, dynamic> map) => TipoOcorrencia(
    id: map['id'] as String,
    familiaId: map['familia_id'] as String,
    nome: map['nome'] as String,
    assuntoEmail: map['assunto_email'] as String,
    textoEmail: map['texto_email'] as String,
    destinatariosDefault: List<String>.from(
      jsonDecode(map['destinatarios_json'] as String? ?? '[]'),
    ),
    ccDefault: List<String>.from(jsonDecode(map['cc_json'] as String? ?? '[]')),
    ativo: (map['ativo'] as int? ?? 1) == 1,
    opcoes: (jsonDecode(map['opcoes_json'] as String? ?? '[]') as List)
        .map((e) => OpcaoTipo.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList(),
  );

  TipoOcorrencia copyWith({
    String? id,
    String? familiaId,
    String? nome,
    String? assuntoEmail,
    String? textoEmail,
    List<String>? destinatariosDefault,
    List<String>? ccDefault,
    bool? ativo,
    List<OpcaoTipo>? opcoes,
  }) => TipoOcorrencia(
    id: id ?? this.id,
    familiaId: familiaId ?? this.familiaId,
    nome: nome ?? this.nome,
    assuntoEmail: assuntoEmail ?? this.assuntoEmail,
    textoEmail: textoEmail ?? this.textoEmail,
    destinatariosDefault: destinatariosDefault ?? this.destinatariosDefault,
    ccDefault: ccDefault ?? this.ccDefault,
    ativo: ativo ?? this.ativo,
    opcoes: opcoes ?? this.opcoes,
  );
}
