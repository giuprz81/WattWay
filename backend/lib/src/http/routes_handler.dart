import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:shelf/shelf.dart';

import '../application/plan_routes.dart';
import '../domain/route_provider.dart';
import 'route_error_dto.dart';
import 'route_request_dto.dart';
import 'route_response_dto.dart';

const routesPath = '/api/v1/routes';
const maxRouteRequestBodyBytes = 16 * 1024;

Handler createRoutesHandler({
  required PlanRoutesUseCase planRoutes,
  String Function()? requestIdFactory,
  UnexpectedRouteErrorReporter? onUnexpectedError,
}) {
  final newRequestId = requestIdFactory ?? _createRequestId;
  return (request) async {
    var requestId = 'req_unavailable';
    try {
      requestId = newRequestId();
    } catch (error, stackTrace) {
      onUnexpectedError?.call(error, stackTrace);
      return _errorResponse(
        requestId,
        const RouteFailureException(RouteFailure.internalError),
      );
    }
    if (!_isRoutesPath(request)) {
      return _errorResponse(
        requestId,
        const RouteFailureException(RouteFailure.requestInvalid),
        statusCode: 404,
      );
    }
    if (request.method != 'POST') {
      return _errorResponse(
        requestId,
        const RouteFailureException(RouteFailure.requestInvalid),
        statusCode: 405,
        headers: const {'allow': 'POST, OPTIONS'},
      );
    }

    try {
      final contentType = request.headers['content-type']
          ?.split(';')
          .first
          .trim()
          .toLowerCase();
      if (contentType != 'application/json') {
        throw const RouteRequestFormatException();
      }
      final requestBytes = await _readLimitedBody(request);
      final requestText = utf8.decode(requestBytes);
      final dto = RouteRequestDto.fromJson(decodeRouteRequest(requestText));
      final routes = await planRoutes(dto.toDomain());
      final response = RouteResponseDto(
        requestId: requestId,
        routes: routes
            .map(RouteResponseOptionDto.fromDomain)
            .toList(growable: false),
      );
      return _jsonResponse(200, response.toJson());
    } on RouteRequestFormatException catch (error) {
      return _errorResponse(
        requestId,
        RouteFailureException(
          RouteFailure.requestInvalid,
          endpoint: error.endpoint,
        ),
      );
    } on _RequestBodyTooLarge {
      return _errorResponse(
        requestId,
        const RouteFailureException(RouteFailure.requestInvalid),
      );
    } on RouteFailureException catch (error) {
      final dto = RouteApiErrorDto.fromFailure(error);
      return _jsonResponse(
        statusCodeFor(dto.code),
        RouteErrorResponseDto(requestId: requestId, error: dto).toJson(),
      );
    } on FormatException {
      return _errorResponse(
        requestId,
        const RouteFailureException(RouteFailure.requestInvalid),
      );
    } catch (error, stackTrace) {
      onUnexpectedError?.call(error, stackTrace);
      return _errorResponse(
        requestId,
        const RouteFailureException(RouteFailure.internalError),
      );
    }
  };
}

Future<List<int>> _readLimitedBody(Request request) async {
  final bytes = BytesBuilder(copy: false);
  var length = 0;
  await for (final chunk in request.read()) {
    length += chunk.length;
    if (length > maxRouteRequestBodyBytes) {
      throw const _RequestBodyTooLarge();
    }
    bytes.add(chunk);
  }
  return bytes.takeBytes();
}

class _RequestBodyTooLarge implements Exception {
  const _RequestBodyTooLarge();
}

Middleware corsMiddleware(List<String> allowedOrigins) {
  final allowed = allowedOrigins.toSet();
  return (innerHandler) => (request) async {
    final origin = request.headers['origin'];
    final isAllowed = origin != null && allowed.contains(origin);

    if (request.method == 'OPTIONS' && _isRoutesPath(request)) {
      if (!isAllowed || !_isAllowedPreflight(request)) {
        return Response.forbidden(null);
      }
      return Response(204, headers: _corsHeaders(origin));
    }

    final response = await innerHandler(request);
    if (!isAllowed) return response;
    return response.change(
      headers: {...response.headers, ..._corsHeaders(origin)},
    );
  };
}

bool _isRoutesPath(Request request) =>
    request.url.pathSegments.join('/') == routesPath.substring(1);

bool _isAllowedPreflight(Request request) {
  if (request.headers['access-control-request-method']?.toUpperCase() !=
      'POST') {
    return false;
  }
  final requestedHeaders = request.headers['access-control-request-headers'];
  if (requestedHeaders == null || requestedHeaders.trim().isEmpty) return true;
  const allowedHeaders = {'accept', 'content-type'};
  return requestedHeaders
      .split(',')
      .map((header) => header.trim().toLowerCase())
      .every(allowedHeaders.contains);
}

Map<String, String> _corsHeaders(String origin) => {
  'access-control-allow-origin': origin,
  'access-control-allow-methods': 'POST, OPTIONS',
  'access-control-allow-headers': 'accept, content-type',
  'access-control-max-age': '3600',
  'vary': 'Origin',
};

Response _errorResponse(
  String requestId,
  RouteFailureException failure, {
  int? statusCode,
  Map<String, String> headers = const {},
}) {
  final error = RouteApiErrorDto.fromFailure(failure);
  return _jsonResponse(
    statusCode ?? statusCodeFor(error.code),
    RouteErrorResponseDto(requestId: requestId, error: error).toJson(),
    headers: headers,
  );
}

Response _jsonResponse(
  int statusCode,
  Map<String, Object> body, {
  Map<String, String> headers = const {},
}) => Response(
  statusCode,
  body: jsonEncode(body),
  headers: {'content-type': 'application/json; charset=utf-8', ...headers},
);

String _createRequestId() {
  final random = Random.secure();
  return 'req_${DateTime.now().microsecondsSinceEpoch}_${random.nextInt(1 << 32).toRadixString(16)}';
}
