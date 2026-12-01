import 'package:flutter/material.dart';

import '../../shared/widgets/feature_placeholder_page.dart';

class VehiclePage extends StatelessWidget {
  const VehiclePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholderPage(
      title: 'Mi vehículo',
      description: 'Configura los datos de tu vehículo para planificar mejor cada viaje.',
      icon: Icons.electric_car_rounded,
    );
  }
}
