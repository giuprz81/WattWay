import 'package:flutter/material.dart';

import '../../shared/widgets/feature_placeholder_page.dart';

class CommunityPage extends StatelessWidget {
  const CommunityPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeaturePlaceholderPage(
      title: 'Comunidad',
      description:
          'Comparte consejos y experiencias con otros conductores eléctricos.',
      icon: Icons.people_alt_outlined,
    );
  }
}
