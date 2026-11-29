// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

// Serv8:Board smoke test.
//
// The board bootstraps through `fetchRuntimeContext`, which has no network
// under the harness, so `BoardApp` renders its fail-closed scaffold.
//
// The client tests prove the board reads the ops service through the proxy and
// that it does not re-derive the numbers: a breach probability and a capacity
// utilisation are decoded as the service sent them.

import 'package:flutter_test/flutter_test.dart';

import 'package:serv8_board/app.dart';
import 'package:serv8_board/bff_transport.dart';
import 'package:serv8_board/board_client.dart';
import 'package:serv8_board/models.dart';

/// A transport that records requests and answers from a lookup table.
class _FakeTransport {
  final List<String> calls = [];
  final Map<String, BffResult> answers;

  _FakeTransport(this.answers);

  BffTransport call({
    required String bffBaseUrl,
    required String serviceName,
    String? csrfToken,
    String? correlationId,
  }) =>
      _FakeClient(this, serviceName);
}

class _FakeClient implements BffTransport {
  _FakeClient(this._owner, this._service);

  final _FakeTransport _owner;
  final String _service;

  @override
  Future<BffResult> get(String path, {Map<String, String>? query}) async {
    _owner.calls.add('GET /proxy/$_service$path');
    return _answer(path);
  }

  @override
  Future<BffResult> post(String path, {Map<String, dynamic>? body}) async {
    _owner.calls.add('POST /proxy/$_service$path');
    return _answer(path);
  }

  @override
  Future<BffResult> put(String path, {Map<String, dynamic>? body}) async {
    _owner.calls.add('PUT /proxy/$_service$path');
    return _answer(path);
  }

  @override
  Future<BffResult> delete(String path) async {
    _owner.calls.add('DELETE /proxy/$_service$path');
    return _answer(path);
  }

  @override
  Future<BffResult> patch(String path, {Map<String, dynamic>? body}) async {
    _owner.calls.add('PATCH /proxy/$_service$path');
    return _answer(path);
  }

  BffResult _answer(String path) =>
      _owner.answers[path] ?? const BffResult(200, <dynamic>[]);
}

void main() {
  testWidgets('BoardApp fails closed when the host is not an instance', (
    tester,
  ) async {
    await tester.pumpWidget(const BoardApp());
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.textContaining('not an enrolled'), findsOneWidget);
  });

  test('the breach watch is read as the service computed it', () async {
    final fake = _FakeTransport({
      '/v1/breach-risk': BffResult(200, [
        {
          'ticket_id': 't1',
          'metric': 'ttr',
          'probability': 0.82,
          'reason': 'no assignee',
        },
      ]),
    });
    final client = BoardClient(
      bffBaseUrl: 'https://bff.example.test',
      transport: fake.call,
    );

    final risks = await client.listBreachRisk();
    expect(risks.single.probability, 0.82);
    expect(risks.single.metric, 'ttr');
    expect(fake.calls.single, 'GET /proxy/ops/v1/breach-risk');
  });

  test('a DR result is a recorded fact, not a recomputation', () async {
    final fake = _FakeTransport({
      '/v1/dr-tests/d1/result': const BffResult(200, {}),
    });
    final client = BoardClient(
      bffBaseUrl: 'https://bff.example.test',
      transport: fake.call,
    );

    await client.recordDrResult('d1', state: 'passed', evidenceRef: 'run-1');
    expect(fake.calls.single, 'POST /proxy/ops/v1/dr-tests/d1/result');
  });

  test('a forecast decision posts to the decide route', () async {
    final fake = _FakeTransport({
      '/v1/capacity/forecasts/f1/decide': const BffResult(200, {}),
    });
    final client = BoardClient(
      bffBaseUrl: 'https://bff.example.test',
      transport: fake.call,
    );

    await client.decideForecast('f1', state: 'accepted');
    expect(fake.calls.single, 'POST /proxy/ops/v1/capacity/forecasts/f1/decide');
  });

  test('a DR test is "passed" only on a passing state', () {
    DrTest run(String state) => DrTest.fromJson({
          'id': 'd',
          'item_id': 'svc',
          'state': state,
        });
    expect(run('passed').passed, isTrue);
    expect(run('failed').passed, isFalse);
    expect(run('pending').passed, isFalse);
  });

  test('availability targets decode the RTO/RPO pair', () {
    final t = AvailabilityTarget.fromJson({
      'id': 'a',
      'item_id': 'svc',
      'target_pct': 99.95,
      'rto_minutes': 60,
      'rpo_minutes': 15,
      'tier': 'gold',
    });
    expect(t.targetPct, 99.95);
    expect(t.rtoMinutes, 60);
    expect(t.rpoMinutes, 15);
  });
}
