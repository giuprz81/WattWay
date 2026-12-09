// ignore: deprecated_member_use
import 'package:flutter/material.dart';

enum EmergencyChargingWarningCategory {
  customerOnlyAccess,
  unavailablePowerEvidence,
  unknownAvailability,
  stationReportedOutOfService,
  compatibleConnectorsReportedOutOfService,
  insufficientData,
  staleEvidence,
  conflictingEvidence,
  unknownAccess,
  unknownCompatibility,
  incompatibleConnectors,
}

/// Reusable, text-led warning treatment for emergency charging results.
class EmergencyChargingWarningBanner extends StatelessWidget {
  const EmergencyChargingWarningBanner({
    super.key,
    required this.category,
    required this.message,
  });

  final EmergencyChargingWarningCategory category;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final icon = switch (category) {
      EmergencyChargingWarningCategory.customerOnlyAccess =>
        Icons.storefront_outlined,
      EmergencyChargingWarningCategory.unavailablePowerEvidence =>
        Icons.bolt_outlined,
      EmergencyChargingWarningCategory.unknownAvailability =>
        Icons.help_outline_rounded,
      EmergencyChargingWarningCategory.stationReportedOutOfService ||
      EmergencyChargingWarningCategory
          .compatibleConnectorsReportedOutOfService =>
        Icons.electrical_services_outlined,
      EmergencyChargingWarningCategory.conflictingEvidence =>
        Icons.compare_arrows_rounded,
      EmergencyChargingWarningCategory.unknownAccess ||
      EmergencyChargingWarningCategory.unknownCompatibility ||
      EmergencyChargingWarningCategory.incompatibleConnectors =>
        Icons.warning_amber_rounded,
      EmergencyChargingWarningCategory.insufficientData ||
      EmergencyChargingWarningCategory.staleEvidence =>
        Icons.info_outline_rounded,
    };

    return Semantics(
      key: ValueKey('emergency-warning-${category.name}'),
      label: 'Advertencia: $message',
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: colors.tertiaryContainer.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.tertiary.withValues(alpha: 0.3)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: colors.tertiary, size: 19),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }
}
