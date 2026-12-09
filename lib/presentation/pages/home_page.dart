import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'community_page.dart';
import 'map_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.routePlannerBuilder,
    required this.vehiclePageBuilder,
    required this.emergencyChargingBuilder,
  });

  final WidgetBuilder routePlannerBuilder;
  final WidgetBuilder vehiclePageBuilder;
  final WidgetBuilder emergencyChargingBuilder;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.bolt_rounded, color: AppTheme.green),
            SizedBox(width: 8),
            Text('WattWay', style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1008),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MOVILIDAD ELÉCTRICA EN ECUADOR',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppTheme.green,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Tu camino,\ncon más energía.',
                      style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        height: 1.05,
                        color: const Color(0xFF18382A),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Planifica viajes eléctricos y encuentra lo que necesitas para seguir adelante.',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: const Color(0xFF5E6E65),
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 24),
                    _RouteCallout(
                      onPressed: () =>
                          _openPage(context, routePlannerBuilder(context)),
                    ),
                    const SizedBox(height: 30),
                    Text(
                      'Explora WattWay',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF18382A),
                      ),
                    ),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, gridConstraints) {
                        final columns = gridConstraints.maxWidth >= 620 ? 2 : 1;
                        final itemWidth =
                            (gridConstraints.maxWidth - (columns - 1) * 12) /
                            columns;

                        return Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            _FeatureTile(
                              width: itemWidth,
                              icon: Icons.map_outlined,
                              title: 'Mapa',
                              subtitle: 'Explora puntos en tu camino',
                              onTap: () => _openPage(context, const MapPage()),
                            ),
                            _FeatureTile(
                              width: itemWidth,
                              icon: Icons.ev_station_rounded,
                              title: 'Cargadores',
                              subtitle: 'Busca carga cerca de ti',
                              onTap: () => _openPage(
                                context,
                                emergencyChargingBuilder(context),
                              ),
                            ),
                            _FeatureTile(
                              width: itemWidth,
                              icon: Icons.electric_car_rounded,
                              title: 'Mi vehículo',
                              subtitle: 'Prepara tu perfil eléctrico',
                              onTap: () => _openPage(
                                context,
                                vehiclePageBuilder(context),
                              ),
                            ),
                            _FeatureTile(
                              width: itemWidth,
                              icon: Icons.people_alt_outlined,
                              title: 'Comunidad',
                              subtitle: 'Conecta con otros conductores',
                              onTap: () =>
                                  _openPage(context, const CommunityPage()),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openPage(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }
}

class _RouteCallout extends StatelessWidget {
  const _RouteCallout({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.green, AppTheme.darkGreen],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.route_rounded, color: Colors.white, size: 30),
          const SizedBox(height: 18),
          Text(
            '¿A dónde quieres llegar?',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Empieza a planificar tu próxima ruta.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: Colors.white.withValues(alpha: 0.88)),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppTheme.darkGreen,
            ),
            icon: const Icon(Icons.arrow_forward_rounded),
            label: const Text('Planificar ruta'),
          ),
        ],
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.width,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final double width;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return SizedBox(
      width: width,
      child: Card(
        margin: EdgeInsets.zero,
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: AppTheme.darkGreen),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
