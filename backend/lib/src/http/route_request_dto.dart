import 'dart:convert';

import '../domain/route_request.dart';

class RouteRequestDto {
  const RouteRequestDto({
    required this.originQuery,
    required this.destinationQuery,
  });

  factory RouteRequestDto.fromJson(Object? json) {
    if (json is! Map<String, dynamic> ||
        !_hasExactly(json.keys, const {'origin', 'destination'})) {
      throw const RouteRequestFormatException();
    }
    final originQuery = _readQuery(json['origin'], RouteEndpoint.origin);
    final destinationQuery = _readQuery(
      json['destination'],
      RouteEndpoint.destination,
    );
    return RouteRequestDto(
      originQuery: originQuery,
      destinationQuery: destinationQuery,
    );
  }

  final String originQuery;
  final String destinationQuery;

  RouteRequest toDomain() => RouteRequest(
    originQuery: originQuery.trim(),
    destinationQuery: destinationQuery.trim(),
  );

  Map<String, Object> toJson() => {
    'origin': {'query': originQuery},
    'destination': {'query': destinationQuery},
  };

  static String _readQuery(Object? location, RouteEndpoint endpoint) {
    if (location is! Map<String, dynamic> ||
        !_hasExactly(location.keys, const {'query'})) {
      throw RouteRequestFormatException(endpoint: endpoint);
    }
    final query = location['query'];
    if (query is! String || query.trim().isEmpty) {
      throw RouteRequestFormatException(endpoint: endpoint);
    }
    return query.trim();
  }

  static bool _hasExactly(Iterable<String> actual, Set<String> expected) =>
      actual.length == expected.length && actual.toSet().containsAll(expected);
}

class RouteRequestFormatException implements Exception {
  const RouteRequestFormatException({this.endpoint});

  final RouteEndpoint? endpoint;
}

Object? decodeRouteRequest(String body) {
  try {
    return jsonDecode(body);
  } on FormatException {
    throw const RouteRequestFormatException();
  }
}
