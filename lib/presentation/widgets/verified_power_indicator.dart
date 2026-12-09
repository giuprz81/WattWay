// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Presents only the verified compatible-connector power supplied by Domain.
class VerifiedPowerIndicator extends StatelessWidget {
  const VerifiedPowerIndicator({
    super.key,
    required this.verifiedMaxCompatiblePowerKw,
  });

  final double? verifiedMaxCompatiblePowerKw;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final power = verifiedMaxCompatiblePowerKw;
    final label = power == null
        ? 'Potencia verificada no disponible'
        : 'Potencia máxima verificada para conectores compatibles: '
              '${_formatPower(power)} kW';

    return Semantics(
      label: label,
      child: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              power == null ? Icons.bolt_outlined : Icons.bolt_rounded,
              size: 19,
              color: power == null ? colors.onSurfaceVariant : colors.primary,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(label)),
          ],
        ),
      ),
    );
  }
}

String _formatPower(double value) => value
    .toStringAsFixed(value.truncateToDouble() == value ? 0 : 1)
    .replaceAll('.', ',');
