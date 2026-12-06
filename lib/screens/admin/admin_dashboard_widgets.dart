import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:latlong2/latlong.dart' show LatLng;
import '../../core/app_theme.dart';
import '../../core/brand_widgets.dart';
import '../../core/roxas_map_config.dart';
import '../../models/incident_model.dart';

class AdminTierColors {
  static const Color immediateRed = Color(0xFFDC2626);
  static const Color immediateRedBg = Color(0xFFFEE2E2);

  static const Color inspectionYellow = Color(0xFFD97706);
  static const Color inspectionYellowText = Color(0xFFB45309);
  static const Color inspectionYellowBg = Color(0xFFFEF3C7);

  static const Color monitoringGreen = Color(0xFF059669);
  static const Color monitoringGreenBg = Color(0xFFD1FAE5);

  static (Color fg, Color bg, Color border) styleFor(String category) {
    switch (category) {
      case RoadDamageCatalog.catImmediateAction:
        return (immediateRed, immediateRedBg, immediateRed);
      case RoadDamageCatalog.catFieldInspection:
        return (
          inspectionYellowText,
          inspectionYellowBg,
          const Color(0xFFF59E0B),
        );
      default:
        return (monitoringGreen, monitoringGreenBg, monitoringGreen);
    }
  }
}

class AdminKpiCard extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final Color accentColor;
  final String trendText;
  final bool trendPositive;
  final VoidCallback? onTap;

  const AdminKpiCard({
    super.key,
    required this.value,
    required this.label,
    required this.icon,
    required this.accentColor,
    required this.trendText,
    this.trendPositive = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final trendBg = trendPositive
        ? const Color(0xFFECFDF5)
        : const Color(0xFFFFF1F2);
    final trendFg = trendPositive
        ? const Color(0xFF059669)
        : const Color(0xFFDC2626);

    return Material(
      color: AppColors.pureWhite,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.subtleBorder),
            boxShadow: const [
              BoxShadow(
                color: Color(0x090F172A),
                blurRadius: 14,
                offset: Offset(0, 6),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _KpiWavePainter(color: accentColor),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: accentColor,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: accentColor.withValues(alpha: 0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(icon, color: AppColors.pureWhite, size: 22),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  value,
                                  style: GoogleFonts.poppins(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.navyDark,
                                    height: 1.05,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: trendBg,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  trendText,
                                  style: GoogleFonts.inter(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: trendFg,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.mutedSlate,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KpiWavePainter extends CustomPainter {
  final Color color;

  const _KpiWavePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.08)
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(size.width * 0.42, size.height)
      ..quadraticBezierTo(
        size.width * 0.68,
        size.height * 0.62,
        size.width,
        size.height * 0.72,
      )
      ..lineTo(size.width, size.height)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _KpiWavePainter oldDelegate) =>
      oldDelegate.color != color;
}

class ReportsOverviewChartCard extends StatelessWidget {
  final List<IncidentModel> incidents;
  final String selectedRange;
  final ValueChanged<String> onRangeChanged;

  const ReportsOverviewChartCard({
    super.key,
    required this.incidents,
    required this.selectedRange,
    required this.onRangeChanged,
  });

  static const ranges = ['7D', '30D', '90D', '1Y'];

  @override
  Widget build(BuildContext context) {
    final buckets = _buildBuckets();
    final xLabels = _buildAxisLabels();

    return SoftCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppColors.primaryOrange.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.bar_chart_rounded,
                      color: AppColors.primaryOrange,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      'Reports Overview',
                      style: GoogleFonts.poppins(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navyDark,
                      ),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppColors.softOffWhite,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.subtleBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: ranges.map((r) {
                    final active = r == selectedRange;
                    return GestureDetector(
                      onTap: () => onRangeChanged(r),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.primaryOrange
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          r,
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: active
                                ? AppColors.pureWhite
                                : AppColors.mutedSlate,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              runSpacing: 6,
              children: const [
                _ChartLegendDot(color: AppColors.primaryOrange, label: 'Total'),
                _ChartLegendDot(
                  color: AdminTierColors.monitoringGreen,
                  label: 'Resolved',
                ),
                _ChartLegendDot(color: Color(0xFFF59E0B), label: 'Pending'),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 175,
            width: double.infinity,
            child: CustomPaint(
              painter: _ReportsSplinePainter(
                totalPoints: buckets.total,
                resolvedPoints: buckets.resolved,
                pendingPoints: buckets.pending,
                xLabels: xLabels,
              ),
            ),
          ),
        ],
      ),
    );
  }

  ({List<double> total, List<double> resolved, List<double> pending})
      _buildBuckets() {
    const bucketCount = 10;
    final days = switch (selectedRange) {
      '7D' => 7,
      '90D' => 90,
      '1Y' => 365,
      _ => 30,
    };
    final now = DateTime.now();
    final start = now.subtract(Duration(days: days));
    final total = List<double>.filled(bucketCount, 0);
    final resolved = List<double>.filled(bucketCount, 0);
    final pending = List<double>.filled(bucketCount, 0);

    for (final inc in incidents) {
      final dt = (inc.createdAt ?? inc.capturedAt ?? now).toLocal();
      final elapsed = dt.difference(start).inMinutes;
      final span = math.max(1, now.difference(start).inMinutes);
      final ratio = (elapsed / span).clamp(0.0, 0.999);
      final idx = (ratio * bucketCount).floor().clamp(0, bucketCount - 1);
      total[idx] += 1;
      if (inc.status == 'resolved') {
        resolved[idx] += 1;
      } else {
        pending[idx] += 1;
      }
    }

    // Build smooth cumulative trend across the window so curves look informative
    // even when most reports arrived recently
    for (int i = 1; i < bucketCount; i++) {
      total[i] += total[i - 1];
      resolved[i] += resolved[i - 1];
      pending[i] += pending[i - 1];
    }

    return (total: total, resolved: resolved, pending: pending);
  }

  List<String> _buildAxisLabels() {
    final days = switch (selectedRange) {
      '7D' => 7,
      '90D' => 90,
      '1Y' => 365,
      _ => 30,
    };
    final now = DateTime.now();
    final start = now.subtract(Duration(days: days));
    final fmt = selectedRange == '1Y'
        ? DateFormat('MMM yy')
        : DateFormat('MMM d');
    return List.generate(5, (i) {
      final t = start.add(Duration(days: ((days * i) / 4).round()));
      return fmt.format(t);
    });
  }
}

class _ChartLegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _ChartLegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppColors.charcoal,
          ),
        ),
      ],
    );
  }
}

class _ReportsSplinePainter extends CustomPainter {
  final List<double> totalPoints;
  final List<double> resolvedPoints;
  final List<double> pendingPoints;
  final List<String> xLabels;

  const _ReportsSplinePainter({
    required this.totalPoints,
    required this.resolvedPoints,
    required this.pendingPoints,
    required this.xLabels,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 30.0;
    const rightPad = 12.0;
    const topPad = 10.0;
    const bottomPad = 24.0;
    final chartW = math.max(1.0, size.width - leftPad - rightPad);
    final chartH = math.max(1.0, size.height - topPad - bottomPad);

    final rawMax = [
      ...totalPoints,
      ...resolvedPoints,
      ...pendingPoints,
    ].fold<double>(0, (m, v) => math.max(m, v));
    final maxY = math.max(4.0, (rawMax * 1.2).ceilToDouble());

    final gridPaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..strokeWidth = 1;

    final labelStyle = GoogleFonts.inter(
      fontSize: 10,
      color: AppColors.mutedSlate,
      fontWeight: FontWeight.w500,
    );

    for (int i = 0; i <= 4; i++) {
      final y = topPad + chartH - (chartH * (i / 4));
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(leftPad + chartW, y),
        gridPaint,
      );
      final tickVal = ((maxY * i) / 4).round().toString();
      final tp = TextPainter(
        text: TextSpan(text: tickVal, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(leftPad - tp.width - 6, y - tp.height / 2));
    }

    for (int i = 0; i < xLabels.length; i++) {
      final x = leftPad + chartW * (i / (xLabels.length - 1));
      final tp = TextPainter(
        text: TextSpan(text: xLabels[i], style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = (x - tp.width / 2).clamp(leftPad, size.width - tp.width);
      tp.paint(canvas, Offset(dx, size.height - bottomPad + 6));
    }

    _drawSeries(
      canvas,
      chartW,
      chartH,
      leftPad,
      topPad,
      maxY,
      totalPoints,
      AppColors.primaryOrange,
      fillAlpha: 0.16,
    );
    _drawSeries(
      canvas,
      chartW,
      chartH,
      leftPad,
      topPad,
      maxY,
      resolvedPoints,
      AdminTierColors.monitoringGreen,
      fillAlpha: 0.10,
    );
    _drawSeries(
      canvas,
      chartW,
      chartH,
      leftPad,
      topPad,
      maxY,
      pendingPoints,
      const Color(0xFFF59E0B),
      fillAlpha: 0.08,
    );
  }

  void _drawSeries(
    Canvas canvas,
    double chartW,
    double chartH,
    double leftPad,
    double topPad,
    double maxY,
    List<double> values,
    Color color, {
    required double fillAlpha,
  }) {
    if (values.length < 2) return;
    final pts = <Offset>[];
    for (int i = 0; i < values.length; i++) {
      final x = leftPad + chartW * (i / (values.length - 1));
      final y = topPad + chartH - (values[i] / maxY) * chartH;
      pts.add(Offset(x, y));
    }

    final strokePath = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final cx = (p0.dx + p1.dx) / 2;
      strokePath.cubicTo(cx, p0.dy, cx, p1.dy, p1.dx, p1.dy);
    }

    final fillPath = Path.from(strokePath)
      ..lineTo(pts.last.dx, topPad + chartH)
      ..lineTo(pts.first.dx, topPad + chartH)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: fillAlpha),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(leftPad, topPad, chartW, chartH));
    canvas.drawPath(fillPath, fillPaint);

    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(strokePath, linePaint);
  }

  @override
  bool shouldRepaint(covariant _ReportsSplinePainter oldDelegate) {
    return oldDelegate.totalPoints != totalPoints ||
        oldDelegate.resolvedPoints != resolvedPoints ||
        oldDelegate.pendingPoints != pendingPoints;
  }
}

class ReportDistributionCard extends StatelessWidget {
  final List<IncidentModel> incidents;
  final int immediateCount;
  final int inspectionCount;
  final int monitoringCount;
  final VoidCallback onOpenMap;

  const ReportDistributionCard({
    super.key,
    required this.incidents,
    required this.immediateCount,
    required this.inspectionCount,
    required this.monitoringCount,
    required this.onOpenMap,
  });

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: AppColors.primaryOrange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.location_on_rounded,
                  color: AppColors.primaryOrange,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Report Distribution',
                  style: GoogleFonts.poppins(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navyDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final stackVertical = constraints.maxWidth < 360;
              final mapBox = GestureDetector(
                onTap: onOpenMap,
                child: Container(
                  height: 196,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.subtleBorder),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _RoxasDistributionMapPainter(
                            incidents: incidents,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 10,
                        top: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.pureWhite,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x18000000),
                                blurRadius: 10,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.location_on_rounded,
                                size: 16,
                                color: AppColors.navyDark,
                              ),
                              const SizedBox(width: 5),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Roxas',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.navyDark,
                                      height: 1.1,
                                    ),
                                  ),
                                  Text(
                                    'Oriental Mindoro',
                                    style: GoogleFonts.inter(
                                      fontSize: 9.5,
                                      color: AppColors.mutedSlate,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );

              final legendColumn = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DistributionTierRow(
                    color: AdminTierColors.immediateRed,
                    title: stackVertical ? 'Immediate Action' : 'Immediate\nAction',
                    count: immediateCount,
                  ),
                  const SizedBox(height: 12),
                  _DistributionTierRow(
                    color: const Color(0xFFF59E0B),
                    title: stackVertical
                        ? 'For Field Inspection'
                        : 'For Field\nInspection',
                    count: inspectionCount,
                  ),
                  const SizedBox(height: 12),
                  _DistributionTierRow(
                    color: AdminTierColors.monitoringGreen,
                    title: stackVertical ? 'For Monitoring' : 'For\nMonitoring',
                    count: monitoringCount,
                  ),
                ],
              );

              if (stackVertical) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    mapBox,
                    const SizedBox(height: 14),
                    legendColumn,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(flex: 3, child: mapBox),
                  const SizedBox(width: 14),
                  Expanded(flex: 2, child: legendColumn),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DistributionTierRow extends StatelessWidget {
  final Color color;
  final String title;
  final int count;

  const _DistributionTierRow({
    required this.color,
    required this.title,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.charcoal,
                  height: 1.2,
                ),
              ),
              Text(
                '($count)',
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mutedSlate,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RoxasDistributionMapPainter extends CustomPainter {
  final List<IncidentModel> incidents;

  const _RoxasDistributionMapPainter({required this.incidents});

  Offset _project(LatLng pt, Size size) {
    const pad = 14.0;
    final usableW = size.width - pad * 2;
    final usableH = size.height - pad * 2;
    final nx = ((pt.longitude - RoxasMapConfig.westLng) /
            (RoxasMapConfig.eastLng - RoxasMapConfig.westLng))
        .clamp(0.0, 1.0);
    final ny = (1.0 -
            ((pt.latitude - RoxasMapConfig.southLat) /
                (RoxasMapConfig.northLat - RoxasMapConfig.southLat)))
        .clamp(0.0, 1.0);
    return Offset(pad + nx * usableW, pad + ny * usableH);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Draw municipality boundary polygon of Roxas, Oriental Mindoro
    final poly = Path();
    final boundary = RoxasMapConfig.municipalBoundary;
    for (int i = 0; i < boundary.length; i++) {
      final p = _project(boundary[i], size);
      if (i == 0) {
        poly.moveTo(p.dx, p.dy);
      } else {
        poly.lineTo(p.dx, p.dy);
      }
    }
    poly.close();

    canvas.drawPath(
      poly,
      Paint()
        ..color = const Color(0xFFDBEAFE)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      poly,
      Paint()
        ..color = const Color(0xFF94A3B8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Subtle schematic highway spine across Roxas
    final highway = Path();
    final pStart = _project(const LatLng(12.660, 121.410), size);
    final pMid = _project(const LatLng(12.610, 121.482), size);
    final pEnd = _project(const LatLng(12.578, 121.522), size);
    highway
      ..moveTo(pStart.dx, pStart.dy)
      ..quadraticBezierTo(pMid.dx, pMid.dy, pEnd.dx, pEnd.dy);
    canvas.drawPath(
      highway,
      Paint()
        ..color = AppColors.pureWhite.withValues(alpha: 0.8)
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke,
    );

    // Plot live prioritized incident pins inside Roxas
    for (final item in incidents.take(14)) {
      final center = _project(LatLng(item.latitude, item.longitude), size);
      final (_, _, borderColor) = AdminTierColors.styleFor(item.priorityCategory);
      canvas.drawCircle(
        center,
        7.5,
        Paint()..color = borderColor.withValues(alpha: 0.25),
      );
      canvas.drawCircle(
        center,
        5.0,
        Paint()..color = borderColor,
      );
      canvas.drawCircle(
        center,
        5.0,
        Paint()
          ..color = AppColors.pureWhite
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RoxasDistributionMapPainter oldDelegate) =>
      oldDelegate.incidents != incidents;
}

class RecentReportsTableCard extends StatelessWidget {
  final List<IncidentModel> incidents;
  final VoidCallback onViewAll;
  final ValueChanged<IncidentModel> onSelectIncident;

  const RecentReportsTableCard({
    super.key,
    required this.incidents,
    required this.onViewAll,
    required this.onSelectIncident,
  });

  @override
  Widget build(BuildContext context) {
    final rows = incidents.take(5).toList();

    return SoftCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: AppColors.primaryOrange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.description_rounded,
                  color: AppColors.primaryOrange,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Recent Reports',
                  style: GoogleFonts.poppins(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navyDark,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onViewAll,
                iconAlignment: IconAlignment.end,
                icon: const Icon(
                  Icons.arrow_forward_rounded,
                  size: 16,
                  color: AppColors.primaryOrange,
                ),
                label: Text(
                  'View All',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryOrange,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  'No road damage reports submitted yet.',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.mutedSlate,
                  ),
                ),
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 640),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: const BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: AppColors.subtleBorder),
                        ),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 82,
                            child: Text('ID', style: _headerStyle()),
                          ),
                          SizedBox(
                            width: 112,
                            child: Text('Location', style: _headerStyle()),
                          ),
                          SizedBox(
                            width: 130,
                            child: Text('Issue Type', style: _headerStyle()),
                          ),
                          SizedBox(
                            width: 138,
                            child: Text('Priority', style: _headerStyle()),
                          ),
                          SizedBox(
                            width: 96,
                            child: Text('Status', style: _headerStyle()),
                          ),
                          SizedBox(
                            width: 140,
                            child: Text('Reported At', style: _headerStyle()),
                          ),
                          const SizedBox(width: 24),
                        ],
                      ),
                    ),
                    ...rows.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final item = entry.value;
                      final shortId = item.id.length >= 4
                          ? '#RP-${item.id.substring(0, 4).toUpperCase()}'
                          : '#RP-${1040 + idx}';
                      final (catFg, catBg, _) =
                          AdminTierColors.styleFor(item.priorityCategory);
                      final dt =
                          (item.capturedAt ?? item.createdAt)?.toLocal();
                      final timeText = dt != null
                          ? DateFormat('MMM d, y · h:mm a').format(dt)
                          : 'Recent';
                      final issueLabel = item.damageType ??
                          item.roadType ??
                          item.category;

                      return InkWell(
                        onTap: () => onSelectIncident(item),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 11,
                          ),
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: AppColors.subtleBorder,
                                width: 0.7,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 82,
                                child: Text(
                                  shortId,
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.charcoal,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 112,
                                child: Text(
                                  item.reporterBarangay,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    color: AppColors.charcoal,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 130,
                                child: Text(
                                  issueLabel,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 12.5,
                                    color: AppColors.charcoal,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 138,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: catBg,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      item.priorityCategory,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: catFg,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 96,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: StatusBadge(status: item.status),
                                ),
                              ),
                              SizedBox(
                                width: 140,
                                child: Text(
                                  timeText,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 11.5,
                                    color: AppColors.mutedSlate,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: AppColors.primaryOrange,
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  TextStyle _headerStyle() => GoogleFonts.inter(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: AppColors.mutedSlate,
      );
}

class AdminQuickActionsCard extends StatelessWidget {
  final VoidCallback onViewMap;
  final VoidCallback onAddReport;
  final VoidCallback onManageUsers;
  final VoidCallback onManageInfrastructure;

  const AdminQuickActionsCard({
    super.key,
    required this.onViewMap,
    required this.onAddReport,
    required this.onManageUsers,
    required this.onManageInfrastructure,
  });

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: AppColors.primaryOrange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.bolt_rounded,
                  color: AppColors.primaryOrange,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Quick Actions',
                style: GoogleFonts.poppins(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navyDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _QuickActionTile(
                  icon: Icons.map_outlined,
                  label: 'View Map',
                  bgColor: AppColors.navyDark,
                  fgColor: AppColors.pureWhite,
                  onTap: onViewMap,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickActionTile(
                  icon: Icons.add_rounded,
                  label: 'Add Report',
                  bgColor: AppColors.primaryOrange,
                  fgColor: AppColors.pureWhite,
                  onTap: onAddReport,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _QuickActionTile(
                  icon: Icons.manage_accounts_outlined,
                  label: 'Manage Users',
                  bgColor: AppColors.softOffWhite,
                  fgColor: AppColors.navyDark,
                  borderColor: AppColors.subtleBorder,
                  onTap: onManageUsers,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickActionTile(
                  icon: Icons.settings_outlined,
                  label: 'Manage Infrastructure',
                  bgColor: AppColors.softOffWhite,
                  fgColor: AppColors.navyDark,
                  borderColor: AppColors.subtleBorder,
                  onTap: onManageInfrastructure,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color bgColor;
  final Color fgColor;
  final Color? borderColor;
  final VoidCallback onTap;

  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.bgColor,
    required this.fgColor,
    this.borderColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: 82,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: borderColor != null ? Border.all(color: borderColor!) : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: fgColor, size: 22),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: fgColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
