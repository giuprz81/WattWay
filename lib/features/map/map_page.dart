import 'package:flutter/material.dart';

import '../../shared/widgets/feature_placeholder_page.dart';

class MapPage extends StatelessWidget {
  const MapPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholderPage(
      title: 'Mapa',
      description:
          'Explora estaciones de carga y puntos de interés en Ecuador.',
      icon: Icons.map_outlined,
    );
  }
}
