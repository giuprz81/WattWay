// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../domain/entities/charging_establishment_type.dart';
import '../../domain/entities/emergency_charging_candidate.dart';
import '../../domain/entities/infrastructure_verification_status.dart';
import '../../domain/entities/station_connector.dart';
import '../theme/app_theme.dart';
import 'availability_observation_indicator.dart';
import 'connector_type_label.dart';
import 'emergency_charging_warning_banner.dart';
import 'station_access_indicator.dart';
import 'verified_power_indicator.dart';

/// Reusable station summary. It receives the Domain assessment explicitly and
/// does not depend on a ViewModel or recalculate recommendation policy.
class EmergencyChargingStationCard extends StatelessWidget {
  const EmergencyChargingStationCard({super.key, required this.candidate});

  final EmergencyChargingCandidate candidate;

  @override
  Widget build(BuildContext context) {
    final station = candidate.station;
    final colors = Theme.of(context).colorScheme;
    final recommended = candidate.isReliableRecommendation;
    final title =
        station.name ?? station.operatorName ?? 'Establecimiento sin nombre';
    final connectorLabels = _compatibleConnectorLabels(
      candidate.matchingConnectors,
    );

    return Card(
      key: ValueKey('emergency-station-${station.id}'),
      color: colors.surface,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: recommended
              ? AppTheme.green.withValues(alpha: 0.28)
              : colors.tertiary.withValues(alpha: 0.4),
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  recommended
                      ? Icons.check_circle_outline_rounded
                      : Icons.warning_amber_rounded,
                  color: recommended ? AppTheme.green : colors.tertiary,
                  size: 21,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    recommended
                        ? 'Recomendación confiable'
                        : 'Requiere revisión',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: recommended ? AppTheme.darkGreen : colors.tertiary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            if (station.establishmentType case final type?) ...[
              const SizedBox(height: 3),
              Text(_establishmentLabel(type)),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 7,
              children: [
                StationAccessIndicator(accessType: station.accessType),
              ],
            ),
            const SizedBox(height: 10),
            _DetailLine(
              icon: Icons.straighten_rounded,
              text:
                  '${_formatDistance(candidate.distanceMeters)} en línea recta '
                  '(distancia aproximada)',
            ),
            if (station.address case final address?)
              _DetailLine(icon: Icons.place_outlined, text: address)
            else if (station.city != null || station.province != null)
              _DetailLine(
                icon: Icons.place_outlined,
                text: [
                  station.city,
                  station.province,
                ].whereType<String>().join(', '),
              )
            else
              const _DetailLine(
                icon: Icons.place_outlined,
                text: 'Dirección no registrada',
              ),
            _DetailLine(
              icon: Icons.verified_outlined,
              text: _infrastructureLabel(
                station.infrastructureVerificationStatus,
              ),
            ),
            if (connectorLabels.isNotEmpty)
              _DetailLine(
                icon: Icons.electrical_services_outlined,
                text: 'Conectores compatibles: ${connectorLabels.join(', ')}',
              ),
            if (station.openingHours case final hours?)
              _DetailLine(
                icon: Icons.schedule_rounded,
                text: 'Horario del establecimiento: $hours',
              ),
            VerifiedPowerIndicator(
              verifiedMaxCompatiblePowerKw:
                  candidate.verifiedMaxCompatiblePowerKw,
            ),
            AvailabilityObservationIndicator(
              availability: candidate.observedAvailability,
              observedAt: candidate.availabilityObservedAt,
              scope: candidate.availabilityScope,
            ),
            for (final warning in _warningMessages(candidate))
              EmergencyChargingWarningBanner(
                category: warning.$1,
                message: warning.$2,
              ),
          ],
        ),
      ),
    );
  }
}

List<(EmergencyChargingWarningCategory, String)> _warningMessages(
  EmergencyChargingCandidate candidate,
) {
  final categories = <EmergencyChargingWarningCategory>{};

  for (final issue in candidate.issues) {
    categories.add(switch (issue) {
      EmergencyChargingCandidateIssue.infrastructurePending ||
      EmergencyChargingCandidateIssue.infrastructureNotConfirmed =>
        EmergencyChargingWarningCategory.insufficientData,
      EmergencyChargingCandidateIssue.accessUnknown =>
        EmergencyChargingWarningCategory.unknownAccess,
      EmergencyChargingCandidateIssue.compatibilityUnknown =>
        EmergencyChargingWarningCategory.unknownCompatibility,
      EmergencyChargingCandidateIssue.incompatibleConnector =>
        EmergencyChargingWarningCategory.incompatibleConnectors,
    });
  }

  for (final issue in candidate.evidenceIssues) {
    categories.add(switch (issue.reason) {
      EmergencyChargingEvidenceIssueReason.disputed =>
        EmergencyChargingWarningCategory.conflictingEvidence,
      EmergencyChargingEvidenceIssueReason.stale ||
      EmergencyChargingEvidenceIssueReason.futureDated =>
        EmergencyChargingWarningCategory.staleEvidence,
      EmergencyChargingEvidenceIssueReason.missing ||
      EmergencyChargingEvidenceIssueReason.unverified ||
      EmergencyChargingEvidenceIssueReason.verificationDateMissing ||
      EmergencyChargingEvidenceIssueReason.evaluationTimeMissing =>
        EmergencyChargingWarningCategory.insufficientData,
    });
  }

  for (final warning in candidate.warnings) {
    categories.add(switch (warning) {
      EmergencyChargingCandidateWarning.customerOnlyAccess =>
        EmergencyChargingWarningCategory.customerOnlyAccess,
      EmergencyChargingCandidateWarning.powerNotVerified =>
        EmergencyChargingWarningCategory.unavailablePowerEvidence,
      EmergencyChargingCandidateWarning.availabilityUnconfirmed =>
        EmergencyChargingWarningCategory.unknownAvailability,
      EmergencyChargingCandidateWarning.stationReportedOutOfService =>
        EmergencyChargingWarningCategory.stationReportedOutOfService,
      EmergencyChargingCandidateWarning
          .compatibleConnectorsReportedOutOfService =>
        EmergencyChargingWarningCategory
            .compatibleConnectorsReportedOutOfService,
    });
  }

  return [
    for (final category in categories) (category, _warningText(category)),
  ];
}

String _warningText(
  EmergencyChargingWarningCategory category,
) => switch (category) {
  EmergencyChargingWarningCategory.customerOnlyAccess =>
    'El acceso es exclusivo para clientes del establecimiento.',
  EmergencyChargingWarningCategory.unavailablePowerEvidence =>
    'La potencia no cuenta con evidencia vigente y no se presenta como '
        'confirmada.',
  EmergencyChargingWarningCategory.unknownAvailability =>
    'No hay una observación de disponibilidad que Domain pueda presentar '
        'como verificada y vigente.',
  EmergencyChargingWarningCategory.stationReportedOutOfService =>
    'La estación se reportó fuera de servicio. La existencia confirmada de '
        'la infraestructura no garantiza que esté operativa.',
  EmergencyChargingWarningCategory.compatibleConnectorsReportedOutOfService =>
    'Todos los conectores compatibles se reportaron fuera de servicio. '
        'La estación se mantiene visible porque su elegibilidad no confirma '
        'operación.',
  EmergencyChargingWarningCategory.insufficientData =>
    'Parte de la información necesaria no tiene evidencia suficiente para '
        'confirmarse.',
  EmergencyChargingWarningCategory.staleEvidence =>
    'La evidencia de algunos datos está vencida o fechada fuera del periodo '
        'vigente.',
  EmergencyChargingWarningCategory.conflictingEvidence =>
    'Hay evidencia contradictoria para algunos datos; no se presentan como '
        'confirmados.',
  EmergencyChargingWarningCategory.unknownAccess =>
    'No se pudo confirmar la condición de acceso.',
  EmergencyChargingWarningCategory.unknownCompatibility =>
    'No se pudo confirmar la compatibilidad con el vehículo.',
  EmergencyChargingWarningCategory.incompatibleConnectors =>
    'Los conectores identificados no coinciden con el perfil del vehículo.',
};

List<String> _compatibleConnectorLabels(List<StationConnector> connectors) {
  final labels = <String>{};
  for (final connector in connectors) {
    final type = connector.type;
    if (type == null) continue;
    labels.add(
      type.label == 'Otro' && connector.sourceTypeLabel != null
          ? 'Otro: ${connector.sourceTypeLabel}'
          : type.label,
    );
  }
  return labels.toList(growable: false);
}

String _formatDistance(double meters) => meters >= 1000
    ? '${(meters / 1000).toStringAsFixed(meters >= 10000 ? 0 : 1).replaceAll('.', ',')} km'
    : '${meters.round()} m';

String _establishmentLabel(ChargingEstablishmentType type) => switch (type) {
  ChargingEstablishmentType.dedicatedStation => 'Electrolinera',
  ChargingEstablishmentType.shoppingMall => 'Centro comercial',
  ChargingEstablishmentType.supermarket => 'Supermercado',
  ChargingEstablishmentType.hotel => 'Hotel',
  ChargingEstablishmentType.parking => 'Estacionamiento',
  ChargingEstablishmentType.dealership => 'Concesionario',
  ChargingEstablishmentType.other => 'Otro establecimiento',
};

String _infrastructureLabel(InfrastructureVerificationStatus status) =>
    switch (status) {
      InfrastructureVerificationStatus.confirmed =>
        'Existencia de infraestructura confirmada',
      InfrastructureVerificationStatus.pending =>
        'Existencia de infraestructura pendiente de verificar',
      InfrastructureVerificationStatus.notConfirmed =>
        'Existencia de infraestructura no confirmada',
    };

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 18,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
