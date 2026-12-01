import 'package:flutter/material.dart';

import '../../shared/widgets/feature_placeholder_page.dart';

class ChargingStationsPage extends StatelessWidget {
  const ChargingStationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholderPage(
      title: 'Cargadores',
      description:
          'Encuentra opciones de carga para acompañarte por el camino.',
      icon: Icons.ev_station_rounded,
    );
  }
}
