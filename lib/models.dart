// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// Wire models for Serv8:Board.
///
/// The operations board reads targets, forecasts, breach risk, DR results and
/// reports. Every number here is a service-stored fact that the app displays
/// and never recomputes: a breach probability the client recalculates is a
/// second implementation of the math, and the whole SLM design rests on there
/// being exactly one (`serv8/DESIGN.md` §2, "deadlines computed once").
library;

double? _num(dynamic v) => v is num ? v.toDouble() : null;
int? _int(dynamic v) =>
    v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
bool _bool(dynamic v) => v == true;
String _str(dynamic v) => v == null ? '' : v.toString();

/// An availability target for one catalogue item.
class AvailabilityTarget {
  final String id;
  final String itemId;
  final double targetPct;
  final int rtoMinutes;
  final int rpoMinutes;
  final String tier;

  const AvailabilityTarget({
    required this.id,
    required this.itemId,
    required this.targetPct,
    required this.rtoMinutes,
    required this.rpoMinutes,
    required this.tier,
  });

  factory AvailabilityTarget.fromJson(Map<String, dynamic> j) =>
      AvailabilityTarget(
        id: _str(j['id']),
        itemId: _str(j['item_id']),
        targetPct: _num(j['target_pct']) ?? 0,
        rtoMinutes: _int(j['rto_minutes']) ?? 0,
        rpoMinutes: _int(j['rpo_minutes']) ?? 0,
        tier: _str(j['tier']),
      );
}

/// A breach-risk row: one ticket, one metric, the service's probability.
class BreachRisk {
  final String ticketId;
  final String metric;
  final double probability;
  final String? reason;

  const BreachRisk({
    required this.ticketId,
    required this.metric,
    required this.probability,
    required this.reason,
  });

  factory BreachRisk.fromJson(Map<String, dynamic> j) => BreachRisk(
        ticketId: _str(j['ticket_id']),
        metric: _str(j['metric']),
        probability: _num(j['probability']) ?? 0,
        reason: j['reason'] as String?,
      );
}

/// A capacity forecast for one resource.
class CapacityForecast {
  final String id;
  final String resourceKind;
  final String resourceRef;
  final double utilisation;
  final String state;

  const CapacityForecast({
    required this.id,
    required this.resourceKind,
    required this.resourceRef,
    required this.utilisation,
    required this.state,
  });

  factory CapacityForecast.fromJson(Map<String, dynamic> j) {
    // The service returns a tuple-derived row; the utilisation key has carried
    // both a projected percentage and a fraction, so both are read.
    final util = _num(j['utilisation']) ??
        _num(j['projected_pct']) ??
        _num(j['projected']) ??
        0;
    return CapacityForecast(
      id: _str(j['id']),
      resourceKind: _str(j['resource_kind']),
      resourceRef: _str(j['resource_ref']),
      utilisation: util,
      state: _str(j['state']),
    );
  }
}

/// A DR test and its result.
class DrTest {
  final String id;
  final String itemId;
  final String state;
  final String? evidenceRef;
  final DateTime? ranAt;

  const DrTest({
    required this.id,
    required this.itemId,
    required this.state,
    required this.evidenceRef,
    required this.ranAt,
  });

  factory DrTest.fromJson(Map<String, dynamic> j) => DrTest(
        id: _str(j['id']),
        itemId: _str(j['item_id']),
        state: _str(j['state']),
        evidenceRef: j['evidence_ref'] as String?,
        ranAt: DateTime.tryParse(_str(j['ran_at'])),
      );

  /// Whether the last result is a pass, which is what an availability reviewer
  /// reads first.
  bool get passed => state == 'passed' || state == 'succeeded';
}

/// A published service report.
class ServiceReport {
  final String id;
  final String period;
  final String periodStart;
  final String periodEnd;

  const ServiceReport({
    required this.id,
    required this.period,
    required this.periodStart,
    required this.periodEnd,
  });

  factory ServiceReport.fromJson(Map<String, dynamic> j) => ServiceReport(
        id: _str(j['id']),
        period: _str(j['period']),
        periodStart: _str(j['period_start']),
        periodEnd: _str(j['period_end']),
      );
}
