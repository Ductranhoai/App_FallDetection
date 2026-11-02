import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../models/sensor_sample.dart';
import '../services/ble_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/ui_kit.dart';

enum ChartMetric {
  impact('Impact', 'g'),
  rotation('Rotation', '°/s'),
  orientation('Orientation', '°'),
  temperature('Temperature', '°C'),
  heartRate('Heart Rate', 'bpm'),
  spo2('SpO₂', '%');

  const ChartMetric(this.label, this.unit);

  final String label;
  final String unit;
}

class ChartsTab extends StatefulWidget {
  const ChartsTab({super.key, required this.ble});

  final BleService ble;

  @override
  State<ChartsTab> createState() => _ChartsTabState();
}

class _ChartsTabState extends State<ChartsTab> {
  ChartMetric _metric = ChartMetric.impact;
  int _rangeSeconds = 60;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ble,
      builder: (context, _) {
        final allSamples = widget.ble.samples;
        final reference = allSamples.isEmpty ? null : allSamples.last.time;
        final windowStart = reference?.subtract(
          Duration(seconds: _rangeSeconds),
        );
        final samples = windowStart == null
            ? const <SensorSample>[]
            : allSamples
                .where((sample) => !sample.time.isBefore(windowStart))
                .toList();
        final series = _buildSeries(samples, reference);
        final values = series
            .expand((item) => item.spots.map((spot) => spot.y))
            .toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            SectionHeader(
              title: 'Sensor charts',
              subtitle: 'Live telemetry from the fall detector',
              trailing: StatusPill(
                label: widget.ble.isTelemetryLive ? 'LIVE' : 'PAUSED',
                tone: widget.ble.isTelemetryLive
                    ? PillTone.success
                    : PillTone.neutral,
                compact: true,
              ),
            ),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ChartMetric.values.map((metric) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(metric.label),
                      selected: _metric == metric,
                      showCheckmark: false,
                      avatar: Icon(
                        _metricIcon(metric),
                        size: 17,
                        color: _metric == metric
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      onSelected: (_) => setState(() => _metric = metric),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 30, label: Text('30s')),
                      ButtonSegment(value: 60, label: Text('1m')),
                      ButtonSegment(value: 120, label: Text('2m')),
                    ],
                    selected: {_rangeSeconds},
                    onSelectionChanged: (value) {
                      setState(() => _rangeSeconds = value.first);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      reference == null
                          ? 'No samples'
                          : formatRelativeTime(reference),
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    Text(
                      '${samples.length} pts',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            _ChartCard(
              metric: _metric,
              rangeSeconds: _rangeSeconds,
              series: series,
              values: values,
              reference: reference,
            ),
            if (values.isNotEmpty) ...[
              const SizedBox(height: 14),
              _SummaryCard(metric: _metric, values: values),
            ],
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    InfoRow(
                      label: 'Stream rate',
                      value: '4 Hz',
                      icon: Icons.stream_rounded,
                    ),
                    const Divider(height: 24),
                    InfoRow(
                      label: 'Session buffer',
                      value: '${widget.ble.sampleCount} / 600 samples',
                      icon: Icons.storage_rounded,
                    ),
                    const Divider(height: 24),
                    InfoRow(
                      label: 'Threshold',
                      value: _metric == ChartMetric.impact
                          ? '2.5 g impact'
                          : _metric == ChartMetric.orientation
                              ? '45° tilt'
                              : '--',
                      icon: Icons.rule_rounded,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Samples are stored in memory for this app session only. '
              'Fall events are saved on this phone separately.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
            ),
          ],
        );
      },
    );
  }

  List<_Series> _buildSeries(
    List<SensorSample> samples,
    DateTime? reference,
  ) {
    if (reference == null) return const [];

    final specs = switch (_metric) {
      ChartMetric.impact => [
          _SeriesSpec(
            label: '|a|',
            color: AppColors.teal,
            valueOf: (sample) => sample.magnitude,
          ),
        ],
      ChartMetric.rotation => [
          _SeriesSpec(
            label: 'X',
            color: AppColors.cyan,
            valueOf: (sample) => sample.gx,
          ),
          _SeriesSpec(
            label: 'Y',
            color: AppColors.violet,
            valueOf: (sample) => sample.gy,
          ),
          _SeriesSpec(
            label: 'Z',
            color: AppColors.warning,
            valueOf: (sample) => sample.gz,
          ),
        ],
      ChartMetric.orientation => [
          _SeriesSpec(
            label: 'Pitch',
            color: AppColors.teal,
            valueOf: (sample) => sample.pitch,
          ),
          _SeriesSpec(
            label: 'Roll',
            color: AppColors.violet,
            valueOf: (sample) => sample.roll,
          ),
        ],
ChartMetric.temperature => [
        _SeriesSpec(
          label: 'Temp',
          color: AppColors.warning,
          valueOf: (sample) => sample.temperature,
        ),
      ],
      ChartMetric.heartRate => [
        _SeriesSpec(
          label: 'HR',
          color: AppColors.danger,
          valueOf: (sample) => sample.heartRate,
        ),
      ],
      ChartMetric.spo2 => [
        _SeriesSpec(
          label: 'SpO₂',
          color: AppColors.cyan,
          valueOf: (sample) => sample.spo2,
        ),
      ],
    };

    return specs.map((spec) {
      final spots = <FlSpot>[];
      for (final sample in samples) {
        final value = spec.valueOf(sample);
        if (value == null) continue;
        final seconds =
            sample.time.difference(reference).inMilliseconds / 1000.0;
        spots.add(FlSpot(seconds, value));
      }
      return _Series(label: spec.label, color: spec.color, spots: spots);
    }).toList();
  }

  IconData _metricIcon(ChartMetric metric) {
    return switch (metric) {
      ChartMetric.impact => Icons.speed_rounded,
      ChartMetric.rotation => Icons.rotate_right_rounded,
      ChartMetric.orientation => Icons.screen_rotation_rounded,
      ChartMetric.temperature => Icons.thermostat_rounded,
      ChartMetric.heartRate => Icons.favorite_rounded,
      ChartMetric.spo2 => Icons.bloodtype_rounded,
    };
  }
}

class _SeriesSpec {
  const _SeriesSpec({
    required this.label,
    required this.color,
    required this.valueOf,
  });

  final String label;
  final Color color;
  final double? Function(SensorSample sample) valueOf;
}

class _Series {
  const _Series({
    required this.label,
    required this.color,
    required this.spots,
  });

  final String label;
  final Color color;
  final List<FlSpot> spots;
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.metric,
    required this.rangeSeconds,
    required this.series,
    required this.values,
    required this.reference,
  });

  final ChartMetric metric;
  final int rangeSeconds;
  final List<_Series> series;
  final List<double> values;
  final DateTime? reference;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bounds = _bounds(metric, values);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${metric.label} over time',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          reference == null
                              ? 'Waiting for telemetry'
                              : 'Last sample ${formatRelativeTime(reference)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (reference != null)
                    StatusPill(
                      label: '${rangeSeconds}s',
                      tone: PillTone.info,
                      compact: true,
                    ),
                ],
              ),
            ),
            if (values.isEmpty)
              SizedBox(
                height: 230,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.show_chart_rounded,
                        size: 36,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'No data to plot yet',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              SizedBox(
                height: 230,
                child: LineChart(
                  LineChartData(
                    minX: -rangeSeconds.toDouble(),
                    maxX: 0.0,
                    minY: bounds.min,
                    maxY: bounds.max,
                    clipData: const FlClipData.all(),
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      horizontalInterval: bounds.interval,
                      getDrawingHorizontalLine: (value) => FlLine(
                        color: theme.dividerTheme.color ??
                            theme.colorScheme.outlineVariant,
                        strokeWidth: 1,
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 40,
                          interval: bounds.interval,
                          getTitlesWidget: (value, meta) {
                            return SideTitleWidget(
                              meta: meta,
                              space: 6,
                              child: Text(
                                _axisLabel(value),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 24,
                          interval: rangeSeconds / 3,
                          getTitlesWidget: (value, meta) {
                            final seconds = value.round();
                            return SideTitleWidget(
                              meta: meta,
                              space: 6,
                              child: Text(
                                seconds == 0 ? 'now' : '${seconds}s',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    extraLinesData: _extraLines(theme, bounds),
                    lineTouchData: const LineTouchData(enabled: false),
                    lineBarsData: [
                      for (var index = 0; index < series.length; index++)
                        LineChartBarData(
                          spots: series[index].spots,
                          color: series[index].color,
                          barWidth: 2.2,
                          isCurved: false,
                          isStrokeCapRound: true,
                          dotData: FlDotData(
                            show: series[index].spots.length <= 2,
                          ),
                          belowBarData: BarAreaData(
                            show: index == 0,
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                series[index].color.withValues(alpha: 0.22),
                                series[index].color.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  duration: Duration.zero,
                ),
              ),
            if (series.isNotEmpty) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: series
                      .map(
                        (item) => Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: item.color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              item.label,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Y axis · ${metric.unit}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _axisLabel(double value) {
    return switch (metric) {
      ChartMetric.impact => value.toStringAsFixed(1),
      ChartMetric.rotation => value.toStringAsFixed(0),
      ChartMetric.orientation => value.toStringAsFixed(0),
      ChartMetric.temperature => value.toStringAsFixed(0),
      ChartMetric.heartRate => value.toStringAsFixed(0),
      ChartMetric.spo2 => value.toStringAsFixed(0),
    };
  }

  ExtraLinesData _extraLines(ThemeData theme, _AxisBounds bounds) {
    final lines = <HorizontalLine>[];
    if (metric == ChartMetric.impact && bounds.max >= 2.5) {
      lines.add(
        HorizontalLine(
          y: 2.5,
          color: theme.colorScheme.error.withValues(alpha: 0.55),
          strokeWidth: 1.2,
          dashArray: const [6, 4],
          label: HorizontalLineLabel(
            show: true,
            alignment: Alignment.topRight,
            padding: const EdgeInsets.only(right: 4, bottom: 2),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.error,
              fontWeight: FontWeight.w600,
            ),
            labelResolver: (_) => '2.5 g',
          ),
        ),
      );
    }
    if (metric == ChartMetric.orientation) {
      for (final tilt in [45.0, -45.0]) {
        if (tilt > bounds.min && tilt < bounds.max) {
          lines.add(
            HorizontalLine(
              y: tilt,
              color: AppColors.warning.withValues(alpha: 0.55),
              strokeWidth: 1.2,
              dashArray: const [6, 4],
              label: HorizontalLineLabel(
                show: true,
                alignment: Alignment.topRight,
                padding: const EdgeInsets.only(right: 4, bottom: 2),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppColors.warning,
                  fontWeight: FontWeight.w600,
                ),
                labelResolver: (_) => '${tilt.round()}°',
              ),
            ),
          );
        }
      }
    }
    return ExtraLinesData(horizontalLines: lines);
  }

  _AxisBounds _bounds(ChartMetric metric, List<double> values) {
    if (values.isEmpty) {
      return switch (metric) {
        ChartMetric.impact => const _AxisBounds(0, 3.2, 0.8),
        ChartMetric.rotation => const _AxisBounds(-100, 100, 50),
        ChartMetric.orientation => const _AxisBounds(-90, 90, 45),
        ChartMetric.temperature => const _AxisBounds(20, 40, 5),
        ChartMetric.heartRate => const _AxisBounds(30, 220, 49),
        ChartMetric.spo2 => const _AxisBounds(70, 100, 8),
      };
    }

    final dataMin = values.reduce(math.min);
    final dataMax = values.reduce(math.max);

    return switch (metric) {
      ChartMetric.impact => _impactBounds(dataMax),
      ChartMetric.rotation => _rotationBounds(values),
      ChartMetric.orientation => _orientationBounds(dataMin, dataMax),
      ChartMetric.temperature => _temperatureBounds(dataMin, dataMax),
      ChartMetric.heartRate => _heartRateBounds(dataMax),
      ChartMetric.spo2 => _spo2Bounds(dataMax),
    };
  }

  _AxisBounds _impactBounds(double dataMax) {
    final maxY = math.max(3.2, dataMax * 1.15);
    return _AxisBounds(0, maxY, maxY / 4);
  }

  _AxisBounds _rotationBounds(List<double> values) {
    final peak = math.max(
      50.0,
      values.map((value) => value.abs()).reduce(math.max) * 1.15,
    );
    return _AxisBounds(-peak, peak, peak / 2);
  }

  _AxisBounds _orientationBounds(double dataMin, double dataMax) {
    final low = math.max(-180.0, math.min(-90.0, dataMin - 10));
    final high = math.min(180.0, math.max(90.0, dataMax + 10));
    return _AxisBounds(low, high, (high - low) / 4);
  }

  _AxisBounds _temperatureBounds(double dataMin, double dataMax) {
    final low = dataMin - 2;
    final high = dataMax + 2;
    return _AxisBounds(low, high, (high - low) / 4);
  }

  _AxisBounds _heartRateBounds(double dataMax) {
    final maxY = math.max(220.0, dataMax * 1.15);
    return _AxisBounds(30.0, maxY, (maxY - 30.0) / 4);
  }

  _AxisBounds _spo2Bounds(double dataMax) {
    final maxY = math.max(100.0, dataMax * 1.1);
    return _AxisBounds(70.0, maxY, (maxY - 70.0) / 4);
  }
}

class _AxisBounds {
  const _AxisBounds(this.min, this.max, this.interval);

  final double min;
  final double max;
  final double interval;
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.metric, required this.values});

  final ChartMetric metric;
  final List<double> values;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final minValue = values.reduce(math.min);
    final maxValue = values.reduce(math.max);
    final average = values.reduce((a, b) => a + b) / values.length;
    const digits = 1;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Window summary',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _SummaryValue(
                  label: 'Min',
                  value: minValue.toStringAsFixed(digits),
                  unit: metric.unit,
                ),
                _SummaryValue(
                  label: 'Average',
                  value: average.toStringAsFixed(digits),
                  unit: metric.unit,
                  highlighted: true,
                ),
                _SummaryValue(
                  label: 'Max',
                  value: maxValue.toStringAsFixed(digits),
                  unit: metric.unit,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryValue extends StatelessWidget {
  const _SummaryValue({
    required this.label,
    required this.value,
    required this.unit,
    this.highlighted = false,
  });

  final String label;
  final String value;
  final String unit;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: highlighted ? theme.colorScheme.primary : null,
                  ),
                ),
              ),
              const SizedBox(width: 3),
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  unit,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
