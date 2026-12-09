// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../domain/entities/charging_station_access_type.dart';

/// Visible, text-based access classification for a charging establishment.
class StationAccessIndicator extends StatelessWidget {
  const StationAccessIndicator({super.key, required this.accessType});

  final ChargingStationAccessType accessType;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (label, icon, color) = switch (accessType) {
      ChargingStationAccessType.public => (
        'Acceso público',
        Icons.public_outlined,
        colors.primary,
      ),
      ChargingStationAccessType.customersOnly => (
        'Acceso exclusivo para clientes',
        Icons.storefront_outlined,
        colors.tertiary,
      ),
      ChargingStationAccessType.unknown => (
        'Acceso desconocido',
        Icons.help_outline_rounded,
        colors.onSurfaceVariant,
      ),
    };

    return Semantics(
      label: 'Condición de acceso: $label',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(color: color, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
