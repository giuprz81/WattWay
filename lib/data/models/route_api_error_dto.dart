import '../../domain/repositories/route_repository.dart';

class RouteApiErrorDto {
  const RouteApiErrorDto({required this.code, this.message, this.endpoint});

  factory RouteApiErrorDto.fromJson(Object? json) {
    if (json is! Map<String, dynamic> ||
        json['error'] is! Map<String, dynamic>) {
      throw const FormatException('Route error response has an invalid shape.');
    }
    final error = json['error']! as Map<String, dynamic>;
    final code = error['code'];
    if (code is! String || code.trim().isEmpty) {
      throw const FormatException('Route error code is missing.');
    }
    final details = error['details'];
    final detailsMap = details is Map<String, dynamic> ? details : null;
    final endpointValue =
        error['endpoint'] ?? detailsMap?['endpoint'] ?? detailsMap?['field'];
    final message = error['message'];

    return RouteApiErrorDto(
      code: code,
      message: message is String ? message : null,
      endpoint: _parseEndpoint(endpointValue),
    );
  }

  final String code;
  final String? message;
  final RouteRequestEndpoint? endpoint;

  static RouteRequestEndpoint? _parseEndpoint(Object? value) =>
      switch (value?.toString().toLowerCase()) {
        'origin' => RouteRequestEndpoint.origin,
        'destination' => RouteRequestEndpoint.destination,
        _ => null,
      };
}
