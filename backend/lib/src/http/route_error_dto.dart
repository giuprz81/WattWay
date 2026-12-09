import '../domain/route_provider.dart';
import '../domain/route_request.dart';

enum PublicRouteErrorCode {
  requestInvalid('REQUEST_INVALID'),
  locationNotFound('LOCATION_NOT_FOUND'),
  locationAmbiguous('LOCATION_AMBIGUOUS'),
  locationNotDrivable('LOCATION_NOT_DRIVABLE'),
  rateLimited('RATE_LIMITED'),
  routeServiceInvalidResponse('ROUTE_SERVICE_INVALID_RESPONSE'),
  routeServiceUnavailable('ROUTE_SERVICE_UNAVAILABLE'),
  routeServiceTimeout('ROUTE_SERVICE_TIMEOUT'),
  internalError('INTERNAL_ERROR');

  const PublicRouteErrorCode(this.value);

  final String value;
}

class RouteErrorResponseDto {
  const RouteErrorResponseDto({required this.requestId, required this.error});

  final String requestId;
  final RouteApiErrorDto error;

  Map<String, Object> toJson() => {
    'requestId': requestId,
    'error': error.toJson(),
  };
}

class RouteApiErrorDto {
  const RouteApiErrorDto({
    required this.code,
    required this.message,
    required this.retryable,
    this.endpoint,
  });

  final PublicRouteErrorCode code;
  final String message;
  final bool retryable;
  final RouteEndpoint? endpoint;

  Map<String, Object> toJson() => {
    'code': code.value,
    'message': message,
    'retryable': retryable,
    if (endpoint != null) 'details': {'endpoint': endpoint!.name},
  };

  factory RouteApiErrorDto.fromFailure(RouteFailureException failure) {
    final code = switch (failure.failure) {
      RouteFailure.requestInvalid => PublicRouteErrorCode.requestInvalid,
      RouteFailure.locationNotFound => PublicRouteErrorCode.locationNotFound,
      RouteFailure.locationAmbiguous => PublicRouteErrorCode.locationAmbiguous,
      RouteFailure.locationNotDrivable =>
        PublicRouteErrorCode.locationNotDrivable,
      RouteFailure.rateLimited => PublicRouteErrorCode.rateLimited,
      RouteFailure.routeServiceInvalidResponse =>
        PublicRouteErrorCode.routeServiceInvalidResponse,
      RouteFailure.routeServiceUnavailable =>
        PublicRouteErrorCode.routeServiceUnavailable,
      RouteFailure.routeServiceTimeout =>
        PublicRouteErrorCode.routeServiceTimeout,
      RouteFailure.internalError => PublicRouteErrorCode.internalError,
    };
    final retryable = switch (code) {
      PublicRouteErrorCode.rateLimited ||
      PublicRouteErrorCode.routeServiceInvalidResponse ||
      PublicRouteErrorCode.routeServiceUnavailable ||
      PublicRouteErrorCode.routeServiceTimeout => true,
      _ => false,
    };
    final message = switch (code) {
      PublicRouteErrorCode.requestInvalid =>
        'La solicitud de ruta no es válida.',
      PublicRouteErrorCode.locationNotFound => 'No se encontró la ubicación.',
      PublicRouteErrorCode.locationAmbiguous =>
        'La ubicación necesita más precisión.',
      PublicRouteErrorCode.locationNotDrivable =>
        'La ubicación no se puede utilizar para conducción.',
      PublicRouteErrorCode.rateLimited =>
        'Se alcanzó el límite de consultas. Inténtalo más tarde.',
      PublicRouteErrorCode.routeServiceInvalidResponse =>
        'El servicio de rutas devolvió una respuesta inválida.',
      PublicRouteErrorCode.routeServiceUnavailable =>
        'El servicio de rutas no está disponible temporalmente.',
      PublicRouteErrorCode.routeServiceTimeout =>
        'La consulta al servicio de rutas agotó el tiempo de espera.',
      PublicRouteErrorCode.internalError =>
        'Ocurrió un error interno al procesar la solicitud.',
    };
    return RouteApiErrorDto(
      code: code,
      message: message,
      retryable: retryable,
      endpoint: failure.endpoint,
    );
  }
}

int statusCodeFor(PublicRouteErrorCode code) => switch (code) {
  PublicRouteErrorCode.requestInvalid => 400,
  PublicRouteErrorCode.locationNotFound ||
  PublicRouteErrorCode.locationAmbiguous ||
  PublicRouteErrorCode.locationNotDrivable => 422,
  PublicRouteErrorCode.rateLimited => 429,
  PublicRouteErrorCode.routeServiceInvalidResponse => 502,
  PublicRouteErrorCode.routeServiceUnavailable => 503,
  PublicRouteErrorCode.routeServiceTimeout => 504,
  PublicRouteErrorCode.internalError => 500,
};
