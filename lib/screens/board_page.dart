// SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
// SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
// SPDX-License-Identifier: Apache-2.0

/// The operations board: breach watch, availability, capacity, and DR.
///
/// Every panel is a read. The only writes are a forecast decision and a DR
/// result, both of which are recorded facts rather than computed ones, so the
/// board cannot become a second source of the SLA math.
library;

import 'package:flutter/material.dart';

import '../app_context.dart';
import '../board_client.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/states.dart';

/// SLA breach risk at or above this probability is "act now" on the board.
const _breachAlert = 0.6;

class BoardPage extends StatefulWidget {
  const BoardPage({super.key});

  @override
  State<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends State<BoardPage> {
  late Future<List<BreachRisk>> _breach;
  late Future<List<AvailabilityTarget>> _availability;
  late Future<List<CapacityForecast>> _capacity;
  late Future<List<DrTest>> _dr;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reload();
  }

  void _reload() {
    final client = BoardScope.of(context).client!;
    _breach = client.listBreachRisk();
    _availability = client.listAvailability();
    _capacity = client.listCapacityForecasts();
    _dr = client.listDrTests();
  }

  Future<void> _decide(CapacityForecast f, String state) async {
    final client = BoardScope.of(context).client!;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await client.decideForecast(f.id, state: state);
      messenger.showSnackBar(
        SnackBar(content: Text('Forecast ${humanise(state)}.')),
      );
      setState(_reload);
    } on BoardApiException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Refused: ${e.operatorMessage}')),
      );
    }
  }

  Future<void> _recordDr(DrTest t, bool passed) async {
    final client = BoardScope.of(context).client!;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await client.recordDrResult(t.id, state: passed ? 'passed' : 'failed');
      messenger.showSnackBar(
        const SnackBar(content: Text('DR result recorded.')),
      );
      setState(_reload);
    } on BoardApiException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Refused: ${e.operatorMessage}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Operations',
          subtitle: 'Every number here is computed once, in the service. The '
              'board displays; it never re-derives.',
          action: IconButton(
            onPressed: () => setState(_reload),
            icon: const Icon(Icons.refresh),
            tooltip: 'Reload',
          ),
        ),
        AsyncView<List<BreachRisk>>(
          future: _breach,
          onRetry: () => setState(_reload),
          loadingLabel: 'Reading breach watch',
          builder: (context, risks) => _BreachSummary(risks: risks),
        ),
        const SizedBox(height: Sentin8Spacing.lg),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AsyncView<List<BreachRisk>>(
                future: _breach,
                onRetry: () => setState(_reload),
                isEmpty: (r) => r.isEmpty,
                emptyHint: 'No ticket is at risk right now.',
                builder: (context, risks) => Panel(
                  title: 'Breach watch (${risks.length})',
                  child: Column(
                    children: [
                      for (final r in risks) _BreachRow(risk: r),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: Sentin8Spacing.lg),
            Expanded(
              child: Column(
                children: [
                  AsyncView<List<AvailabilityTarget>>(
                    future: _availability,
                    onRetry: () => setState(_reload),
                    isEmpty: (a) => a.isEmpty,
                    emptyHint: 'No availability targets declared.',
                    builder: (context, targets) => Panel(
                      title: 'Availability targets (${targets.length})',
                      child: Column(
                        children: [
                          for (final t in targets) _AvailabilityRow(target: t),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: Sentin8Spacing.lg),
                  AsyncView<List<CapacityForecast>>(
                    future: _capacity,
                    onRetry: () => setState(_reload),
                    isEmpty: (c) => c.isEmpty,
                    emptyHint: 'No capacity forecasts.',
                    builder: (context, forecasts) => Panel(
                      title: 'Capacity forecasts (${forecasts.length})',
                      child: Column(
                        children: [
                          for (final f in forecasts)
                            _ForecastRow(
                              forecast: f,
                              onDecide: (s) => _decide(f, s),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: Sentin8Spacing.lg),
        AsyncView<List<DrTest>>(
          future: _dr,
          onRetry: () => setState(_reload),
          isEmpty: (d) => d.isEmpty,
          emptyHint: 'No DR tests scheduled.',
          builder: (context, tests) => Panel(
            title: 'DR tests (${tests.length})',
            child: Column(
              children: [
                for (final t in tests)
                  _DrRow(test: t, onRecord: (p) => _recordDr(t, p)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BreachSummary extends StatelessWidget {
  const _BreachSummary({required this.risks});
  final List<BreachRisk> risks;

  @override
  Widget build(BuildContext context) {
    final atRisk = risks.where((r) => r.probability >= _breachAlert).length;
    return Row(
      children: [
        Expanded(
          child: MetricTile(
            label: 'At risk now',
            value: '$atRisk',
            caption: 'probability ≥ ${(_breachAlert * 100).round()}%',
            color: atRisk == 0 ? Sentin8Colors.success : Sentin8Colors.error,
            icon: Icons.timer_outlined,
          ),
        ),
        const SizedBox(width: Sentin8Spacing.md),
        Expanded(
          child: MetricTile(
            label: 'Watched',
            value: '${risks.length}',
            caption: 'tickets with a live clock',
            icon: Icons.visibility_outlined,
          ),
        ),
      ],
    );
  }
}

class _BreachRow extends StatelessWidget {
  const _BreachRow({required this.risk});
  final BreachRisk risk;

  @override
  Widget build(BuildContext context) {
    final pct = (risk.probability * 100).clamp(0, 100).toStringAsFixed(0);
    final color = risk.probability >= _breachAlert
        ? Sentin8Colors.error
        : risk.probability >= 0.3
            ? Sentin8Colors.warning
            : Sentin8Colors.success;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Sentin8Colors.border)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Text(risk.metric.toUpperCase(),
                style: Sentin8Text.labelSmall
                    .copyWith(fontWeight: FontWeight.w700)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ticket ${risk.ticketId}',
                    style: Sentin8Text.labelSmall.copyWith(
                      fontFamily: 'monospace',
                      color: Sentin8Colors.textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis),
                if (risk.reason != null)
                  Text(risk.reason!,
                      style: Sentin8Text.labelSmall
                          .copyWith(color: Sentin8Colors.textSecondary)),
              ],
            ),
          ),
          SizedBox(
            width: 120,
            child: LinearProgressIndicator(
              value: risk.probability.clamp(0, 1),
              minHeight: 6,
              color: color,
              backgroundColor: Sentin8Colors.border,
            ),
          ),
          const SizedBox(width: Sentin8Spacing.sm),
          SizedBox(
            width: 44,
            child: Text('$pct%',
                textAlign: TextAlign.right,
                style: Sentin8Text.labelSmall.copyWith(color: color)),
          ),
        ],
      ),
    );
  }
}

class _AvailabilityRow extends StatelessWidget {
  const _AvailabilityRow({required this.target});
  final AvailabilityTarget target;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Sentin8Colors.border)),
      ),
      child: Row(
        children: [
          const Icon(Icons.dns_outlined,
              size: 16, color: Sentin8Colors.textSecondary),
          const SizedBox(width: Sentin8Spacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${target.targetPct.toStringAsFixed(2)}% uptime',
                    style: Sentin8Text.bodyMedium),
                Text(
                  'tier ${target.tier} · RTO ${target.rtoMinutes}m · '
                  'RPO ${target.rpoMinutes}m',
                  style: Sentin8Text.labelSmall
                      .copyWith(color: Sentin8Colors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ForecastRow extends StatelessWidget {
  const _ForecastRow({required this.forecast, required this.onDecide});
  final CapacityForecast forecast;
  final ValueChanged<String> onDecide;

  @override
  Widget build(BuildContext context) {
    final hot = forecast.utilisation >= 0.85;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Sentin8Spacing.sm),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Sentin8Colors.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${forecast.resourceKind} ${forecast.resourceRef}',
                    style: Sentin8Text.bodyMedium),
                Text(
                  '${(forecast.utilisation * 100).toStringAsFixed(0)}% projected'
                  '${hot ? ' · scale advised' : ''}',
                  style: Sentin8Text.labelSmall.copyWith(
                    color:
                        hot ? Sentin8Colors.warning : Sentin8Colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          StateChip(forecast.state),
          const SizedBox(width: Sentin8Spacing.sm),
          TextButton(
            onPressed: () => onDecide('accepted'),
            child: const Text('Accept'),
          ),
          TextButton(
            onPressed: () => onDecide('dismissed'),
            child: const Text('Dismiss'),
          ),
        ],
      ),
    );
  }
}

class _DrRow extends StatelessWidget {
  const _DrRow({required this.test, required this.onRecord});
  final DrTest test;
  final ValueChanged<bool> onRecord;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Sentin8Spacing.sm),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Sentin8Colors.border)),
      ),
      child: Row(
        children: [
          Icon(
            test.passed ? Icons.verified_outlined : Icons.pending_outlined,
            size: 16,
            color:
                test.passed ? Sentin8Colors.success : Sentin8Colors.textSecondary,
          ),
          const SizedBox(width: Sentin8Spacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('test ${test.id}',
                    style: Sentin8Text.bodyMedium
                        .copyWith(fontFamily: 'monospace'),
                    overflow: TextOverflow.ellipsis),
                Text(
                  'service ${test.itemId}'
                  '${test.evidenceRef == null ? '' : ' · evidence attached'}',
                  style: Sentin8Text.labelSmall
                      .copyWith(color: Sentin8Colors.textSecondary),
                ),
              ],
            ),
          ),
          StateChip(test.state),
          const SizedBox(width: Sentin8Spacing.sm),
          TextButton(
            onPressed: () => onRecord(true),
            child: const Text('Pass'),
          ),
          TextButton(
            onPressed: () => onRecord(false),
            child: const Text('Fail'),
          ),
        ],
      ),
    );
  }
}
