import 'route_energy_estimator.dart';
import '../entities/route_option.dart';

class RouteEvaluation {
  const RouteEvaluation({required this.route, required this.energy});

  final RouteOption route;
  final RouteEnergyEstimate energy;
}

enum RouteComparisonBadge {
  fastest,
  fastestTie,
  lowestConsumption,
  lowestConsumptionTie,
  balanced,
  balancedTie,
}

class RouteComparison {
  RouteComparison._(
    List<RouteEvaluation> routes,
    List<Set<RouteComparisonBadge>> badges,
  ) : routes = List<RouteEvaluation>.unmodifiable(routes),
      _badgesByRoute = List<Set<RouteComparisonBadge>>.unmodifiable(
        badges.map(Set<RouteComparisonBadge>.unmodifiable),
      );

  factory RouteComparison.evaluate(List<RouteEvaluation> routes) {
    final badges = List.generate(
      routes.length,
      (_) => <RouteComparisonBadge>{},
    );
    if (routes.length < 2) {
      return RouteComparison._(routes, badges);
    }

    final fastest = _minimumIndices(
      routes.map((route) => route.route.duration.inMicroseconds).toList(),
    );
    final lowestConsumption = _minimumIndices(
      routes.map((route) => route.energy.energyRequiredKwh).toList(),
    );
    final balanced = _balancedIndices(routes);

    _addResultBadges(
      badges,
      fastest,
      winner: RouteComparisonBadge.fastest,
      tie: RouteComparisonBadge.fastestTie,
    );
    _addResultBadges(
      badges,
      lowestConsumption,
      winner: RouteComparisonBadge.lowestConsumption,
      tie: RouteComparisonBadge.lowestConsumptionTie,
    );
    _addResultBadges(
      badges,
      balanced,
      winner: RouteComparisonBadge.balanced,
      tie: RouteComparisonBadge.balancedTie,
    );
    return RouteComparison._(routes, badges);
  }

  final List<RouteEvaluation> routes;
  final List<Set<RouteComparisonBadge>> _badgesByRoute;

  Set<RouteComparisonBadge> badgesFor(int routeIndex) =>
      _badgesByRoute[routeIndex];

  static void _addResultBadges(
    List<Set<RouteComparisonBadge>> badges,
    List<int> matchingIndices, {
    required RouteComparisonBadge winner,
    required RouteComparisonBadge tie,
  }) {
    if (matchingIndices.length == 1) {
      badges[matchingIndices.single].add(winner);
      return;
    }
    for (final index in matchingIndices) {
      badges[index].add(tie);
    }
  }

  static List<int> _minimumIndices(List<num> values) {
    var minimum = values.first;
    for (final value in values.skip(1)) {
      if (value < minimum) minimum = value;
    }
    return [
      for (var index = 0; index < values.length; index++)
        if (values[index] == minimum) index,
    ];
  }

  static List<int> _balancedIndices(List<RouteEvaluation> routes) {
    final durations = routes
        .map((route) => route.route.duration.inMicroseconds.toDouble())
        .toList();
    final consumptions = routes
        .map((route) => route.energy.energyRequiredKwh)
        .toList();
    final minDuration = durations.reduce((a, b) => a < b ? a : b);
    final maxDuration = durations.reduce((a, b) => a > b ? a : b);
    final minConsumption = consumptions.reduce((a, b) => a < b ? a : b);
    final maxConsumption = consumptions.reduce((a, b) => a > b ? a : b);

    final scores = <double>[];
    for (var index = 0; index < routes.length; index++) {
      final durationSpan = maxDuration - minDuration;
      final consumptionSpan = maxConsumption - minConsumption;
      final normalizedDuration = durationSpan == 0
          ? 0.0
          : (durations[index] - minDuration) / durationSpan;
      final normalizedConsumption = consumptionSpan == 0
          ? 0.0
          : (consumptions[index] - minConsumption) / consumptionSpan;
      final score = (normalizedDuration + normalizedConsumption) / 2;
      scores.add(score);
    }
    return _minimumIndices(scores);
  }
}
