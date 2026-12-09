import 'dart:io' show stderr;

/// Writes sanitized diagnostics for unexpected backend failures.
///
/// Request bodies, headers, and environment configuration are never accepted
/// by this logger. Known credential forms and configured secret values are
/// redacted from both exception messages and stack traces.
class BackendDiagnosticLogger {
  BackendDiagnosticLogger({
    Iterable<String> sensitiveValues = const [],
    void Function(String message)? writeLine,
  }) : _sensitiveValues = List.unmodifiable(
         sensitiveValues.where((value) => value.isNotEmpty),
       ),
       _writeLine = writeLine ?? _writeToStderr;

  static final _credentialPattern = RegExp(
    r'((?:x-goog-api-key|authorization|google_routes_api_key|api[_-]?key|token|secret|password)\s*[:=]\s*)(?:bearer\s+)?[^\s,;}\]]+',
    caseSensitive: false,
  );
  static final _googleApiKeyPattern = RegExp(r'\bAIza[0-9A-Za-z_-]{20,}\b');

  final List<String> _sensitiveValues;
  final void Function(String message) _writeLine;

  void logUnexpected({
    required String context,
    required Object error,
    required StackTrace stackTrace,
  }) {
    final message = _redact(error.toString());
    final trace = _redact(stackTrace.toString());
    final diagnostic =
        'Unexpected backend error in $context '
        '(${error.runtimeType}): $message\n$trace';
    _writeDiagnostic(diagnostic);
  }

  void logUpstreamHttpFailure({
    required int statusCode,
    required String mappedFailure,
  }) {
    _writeDiagnostic(
      'Google Routes returned HTTP $statusCode; WattWay mapped it to '
      '$mappedFailure. Response body and request details omitted.',
    );
  }

  void _writeDiagnostic(String diagnostic) {
    try {
      _writeLine(diagnostic);
    } catch (_) {
      // Diagnostics are best effort and must not alter the public response.
    }
  }

  String _redact(String value) {
    var sanitized = value;
    for (final secret in _sensitiveValues) {
      sanitized = sanitized.replaceAll(secret, '[REDACTED]');
    }
    return sanitized
        .replaceAll(_googleApiKeyPattern, '[REDACTED]')
        .replaceAllMapped(
          _credentialPattern,
          (match) => '${match[1]}[REDACTED]',
        );
  }

  static void _writeToStderr(String message) => stderr.writeln(message);
}
