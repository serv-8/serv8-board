// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// Serv8:Board's typed BFF client.
///
/// The board is read-mostly: it displays availability targets, the breach
/// watch, capacity forecasts, DR tests and reports, and it records a DR result
/// and a forecast decision. It does not recompute any of the numbers it shows.
library;

import 'bff_transport.dart';
import 'models.dart';

/// The service the board reads.
class BoardClient {
  BoardClient({
    required String bffBaseUrl,
    String? csrfToken,
    String? correlationId,
    TransportFactory? transport,
  })  : _bffBaseUrl = bffBaseUrl,
        _csrf = csrfToken,
        _correlationId = correlationId,
        _transport = transport ?? defaultTransport;

  final String _bffBaseUrl;
  final String? _csrf;
  final String? _correlationId;
  final TransportFactory _transport;

  BffTransport _svc(String name) => _transport(
        bffBaseUrl: _bffBaseUrl,
        serviceName: name,
        csrfToken: _csrf,
        correlationId: _correlationId,
      );

  /// `GET /v1/availability-targets`
  Future<List<AvailabilityTarget>> listAvailability() async {
    final r = await _svc('ops').get('/v1/availability-targets');
    return _list(r, AvailabilityTarget.fromJson);
  }

  /// `PUT /v1/availability-targets`
  Future<void> putAvailability(AvailabilityTarget t) async {
    final r = await _svc('ops').put('/v1/availability-targets', body: {
      'item_id': t.itemId,
      'target_pct': t.targetPct,
      'rto_minutes': t.rtoMinutes,
      'rpo_minutes': t.rpoMinutes,
      'tier': t.tier,
    });
    _ensureOk(r);
  }

  /// `GET /v1/breach-risk`
  Future<List<BreachRisk>> listBreachRisk() async {
    final r = await _svc('ops').get('/v1/breach-risk');
    return _list(r, BreachRisk.fromJson);
  }

  /// `GET /v1/capacity/forecasts`
  Future<List<CapacityForecast>> listCapacityForecasts() async {
    final r = await _svc('ops').get('/v1/capacity/forecasts');
    return _list(r, CapacityForecast.fromJson);
  }

  /// `POST /v1/capacity/forecasts/{id}/decide`
  Future<void> decideForecast(String id, {required String state}) async {
    final r = await _svc('ops')
        .post('/v1/capacity/forecasts/$id/decide', body: {'state': state});
    _ensureOk(r);
  }

  /// `GET /v1/dr-tests`
  Future<List<DrTest>> listDrTests() async {
    final r = await _svc('ops').get('/v1/dr-tests');
    return _list(r, DrTest.fromJson);
  }

  /// `POST /v1/dr-tests/{id}/result`
  Future<void> recordDrResult(
    String id, {
    required String state,
    String? evidenceRef,
  }) async {
    final r = await _svc('ops').post('/v1/dr-tests/$id/result', body: {
      'state': state,
      if (evidenceRef != null) 'evidence_ref': evidenceRef,
    });
    _ensureOk(r);
  }

  /// `GET /v1/reports/{id}`
  Future<ServiceReport> getReport(String id) async {
    final r = await _svc('ops').get('/v1/reports/$id');
    return ServiceReport.fromJson(_one(r));
  }
}

void _ensureOk(BffResult r) {
  if (r.ok) return;
  final body = r.body;
  final message =
      body is Map ? (body['message'] ?? body['error'] ?? '$body') : '$body';
  throw BoardApiException('$message', r.status);
}

List<T> _list<T>(BffResult r, T Function(Map<String, dynamic>) build) {
  _ensureOk(r);
  final body = r.body;
  final raw = body is List
      ? body
      : body is Map
          ? (body['items'] ?? body['rows'] ?? body['data'])
          : null;
  if (raw is! List) return const [];
  return raw.whereType<Map<String, dynamic>>().map(build).toList();
}

Map<String, dynamic> _one(BffResult r) {
  _ensureOk(r);
  final body = r.body;
  if (body is Map<String, dynamic>) {
    final inner = body['data'];
    if (inner is Map<String, dynamic>) return inner;
    return body;
  }
  throw BoardApiException(
      'expected one object, got ${body.runtimeType}', r.status);
}

/// A refused or failed call.
class BoardApiException implements Exception {
  final String message;
  final int status;

  const BoardApiException(this.message, this.status);

  bool get isForbidden => status == 403;
  bool get isNotFound => status == 404;

  String get operatorMessage => isForbidden
      ? 'You do not have the operations scope for this. Ask an environment '
          'administrator to grant it.'
      : message;

  @override
  String toString() => 'BoardApiException($status): $message';
}
