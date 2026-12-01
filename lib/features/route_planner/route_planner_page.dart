import 'package:flutter/material.dart';

import '../../shared/widgets/feature_placeholder_page.dart';

class RoutePlannerPage extends StatelessWidget {
  const RoutePlannerPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholderPage(
      title: 'Planificar ruta',
      description:
          'Organiza tu viaje según tu destino, autonomía y paradas de carga.',
      icon: Icons.alt_route_rounded,
    );
  }
}
