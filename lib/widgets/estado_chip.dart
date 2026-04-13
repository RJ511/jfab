import 'package:flutter/material.dart';
import '../data/models/ocorrencia.dart';

class EstadoChip extends StatelessWidget {
  final EstadoOcorrencia estado;
  final bool small;

  const EstadoChip({super.key, required this.estado, this.small = false});

  @override
  Widget build(BuildContext context) {
    final (color, icon) = _props();
    final fontSize = small ? 10.0 : 12.0;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: small ? 6 : 8,
        vertical: small ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: small ? 10 : 13, color: color),
          const SizedBox(width: 3),
          Text(
            estado.label,
            style: TextStyle(
              fontSize: fontSize,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  (Color, IconData) _props() {
    switch (estado) {
      case EstadoOcorrencia.pendente:
        return (Colors.orange, Icons.schedule);
      case EstadoOcorrencia.enviada:
        return (Colors.blue, Icons.send);
      case EstadoOcorrencia.emProgresso:
        return (Colors.purple, Icons.engineering);
      case EstadoOcorrencia.resolvida:
        return (Colors.green, Icons.check_circle);
      case EstadoOcorrencia.fechada:
        return (Colors.grey, Icons.archive);
    }
  }
}
