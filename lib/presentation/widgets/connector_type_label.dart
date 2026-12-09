import '../../domain/entities/connector_type.dart';

/// Human-readable connector names belong to Presentation, not Domain.
extension ConnectorTypeLabel on ConnectorType {
  String get label => switch (this) {
    ConnectorType.type1 => 'Tipo 1 (J1772)',
    ConnectorType.type2 => 'Tipo 2 (Mennekes)',
    ConnectorType.ccs1 => 'CCS1',
    ConnectorType.ccs2 => 'CCS2',
    ConnectorType.chademo => 'CHAdeMO',
    ConnectorType.gbT => 'GB/T',
    ConnectorType.nacs => 'NACS (SAE J3400)',
    ConnectorType.other => 'Otro',
  };
}
