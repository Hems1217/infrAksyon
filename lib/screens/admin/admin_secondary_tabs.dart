import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/api_config.dart';
import '../../core/app_theme.dart';
import '../../core/brand_widgets.dart';
import '../../core/roxas_map_config.dart';
import '../../models/incident_model.dart';
import '../../models/user_model.dart';
import 'admin_dashboard_widgets.dart';

class AdminUsersTab extends StatefulWidget {
  final List<UserModel> users;
  final bool loading;
  final Future<void> Function() onRefresh;
  final Future<void> Function(UserModel user, String nextStatus) onUpdateStatus;

  const AdminUsersTab({
    super.key,
    required this.users,
    required this.loading,
    required this.onRefresh,
    required this.onUpdateStatus,
  });

  @override
  State<AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends State<AdminUsersTab> {
  String _filter = 'All';
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.users.where((u) {
      final matchesStatus =
          _filter == 'All' || u.status.toLowerCase() == _filter.toLowerCase();
      final q = _query.trim().toLowerCase();
      final matchesQuery = q.isEmpty ||
          u.fullName.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q) ||
          u.barangay.toLowerCase().contains(q);
      return matchesStatus && matchesQuery;
    }).toList();

    return RefreshIndicator(
      color: AppColors.primaryOrange,
      onRefresh: widget.onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Registered Users',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navyDark,
                      ),
                    ),
                    Text(
                      'Review resident verifications and approve Roxas community accounts.',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: AppColors.mutedSlate,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                onPressed: widget.onRefresh,
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'Refresh users',
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 280,
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Search name, email, or barangay...',
                    prefixIcon: Icon(Icons.search_rounded, size: 19),
                    isDense: true,
                  ),
                ),
              ),
              ...['All', 'Pending', 'Approved', 'Rejected'].map((tab) {
                final selected = _filter == tab;
                return ChoiceChip(
                  label: Text(tab),
                  selected: selected,
                  onSelected: (_) => setState(() => _filter = tab),
                  selectedColor: AppColors.primaryOrange,
                  backgroundColor: AppColors.pureWhite,
                  labelStyle: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? AppColors.pureWhite : AppColors.charcoal,
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 16),
          if (widget.loading && widget.users.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primaryOrange),
              ),
            )
          else if (filtered.isEmpty)
            SoftCard(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'No user accounts match the current filter.',
                  style: GoogleFonts.inter(color: AppColors.mutedSlate),
                ),
              ),
            )
          else
            ...filtered.map(
              (u) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SoftCard(
                  padding: const EdgeInsets.all(15),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isCompact = constraints.maxWidth < 520;
                      final userInfo = Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 21,
                            backgroundColor: u.role == 'admin'
                                ? AppColors.navyDark
                                : AppColors.primaryOrange
                                    .withValues(alpha: 0.14),
                            child: Text(
                              u.fullName.isNotEmpty
                                  ? u.fullName[0].toUpperCase()
                                  : 'U',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w700,
                                color: u.role == 'admin'
                                    ? AppColors.pureWhite
                                    : AppColors.primaryOrange,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment:
                                      WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      u.fullName,
                                      style: GoogleFonts.poppins(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.navyDark,
                                      ),
                                    ),
                                    StatusBadge(status: u.status),
                                    if (u.role == 'admin')
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.navyDark,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          'Admin',
                                          style: GoogleFonts.inter(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.pureWhite,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${u.email}${u.age != null ? ' · Age ${u.age}' : ''} · ${u.barangay} · ID: ${u.idType}',
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: AppColors.mutedSlate,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );

                      final actions = u.role == 'admin'
                          ? const SizedBox.shrink()
                          : Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                if (u.idPhotoUrl != null || u.selfieUrl != null)
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        _showUserKycDialog(context, u),
                                    icon: const Icon(
                                      Icons.badge_outlined,
                                      size: 16,
                                    ),
                                    label: const Text('View ID'),
                                  ),
                                if (u.status != 'approved')
                                  FilledButton.tonal(
                                    onPressed: () =>
                                        widget.onUpdateStatus(u, 'approved'),
                                    style: FilledButton.styleFrom(
                                      backgroundColor:
                                          AdminTierColors.monitoringGreenBg,
                                      foregroundColor:
                                          AdminTierColors.monitoringGreen,
                                    ),
                                    child: const Text('Approve'),
                                  ),
                                if (u.status == 'pending')
                                  OutlinedButton(
                                    onPressed: () =>
                                        widget.onUpdateStatus(u, 'rejected'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor:
                                          AdminTierColors.immediateRed,
                                      side: const BorderSide(
                                        color: AdminTierColors.immediateRed,
                                      ),
                                    ),
                                    child: const Text('Decline'),
                                  ),
                              ],
                            );

                      if (isCompact) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            userInfo,
                            if (u.role != 'admin') ...[
                              const SizedBox(height: 10),
                              actions,
                            ],
                          ],
                        );
                      }

                      return Row(
                        children: [
                          Expanded(child: userInfo),
                          if (u.role != 'admin') ...[
                            const SizedBox(width: 10),
                            actions,
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showUserKycDialog(BuildContext context, UserModel user) {
    final idUrl = ApiConfig.resolveMediaUrl(user.idPhotoUrl);
    final selfieUrl = ApiConfig.resolveMediaUrl(user.selfieUrl);

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.pureWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        user.fullName,
                        style: GoogleFonts.poppins(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navyDark,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                Text(
                  '${user.email} · ${user.phone}${user.age != null ? ' · Age ${user.age}' : ''}\n${user.barangay} · ${user.address}\nID: ${user.idType}',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    color: AppColors.mutedSlate,
                    height: 1.4,
                  ),
                ),
                if (idUrl != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Government ID Photo',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      idUrl,
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ],
                if (selfieUrl != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Selfie Verification',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      selfieUrl,
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ],
                if (user.status != 'approved') ...[
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      if (user.status == 'pending') ...[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              widget.onUpdateStatus(user, 'rejected');
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AdminTierColors.immediateRed,
                              side: const BorderSide(
                                color: AdminTierColors.immediateRed,
                              ),
                            ),
                            child: const Text('Decline'),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            widget.onUpdateStatus(user, 'approved');
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AdminTierColors.monitoringGreen,
                          ),
                          child: const Text('Approve User'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AdminInfrastructureTab extends StatefulWidget {
  final List<IncidentModel> incidents;
  final VoidCallback onOpenMap;

  const AdminInfrastructureTab({
    super.key,
    required this.incidents,
    required this.onOpenMap,
  });

  @override
  State<AdminInfrastructureTab> createState() => _AdminInfrastructureTabState();
}

class _AdminInfrastructureTabState extends State<AdminInfrastructureTab> {
  List<RoxasRoadSegment> _roads = const [];

  @override
  void initState() {
    super.initState();
    RoxasMapConfig.loadRoadNetwork().then((list) {
      if (mounted) setState(() => _roads = list);
    });
  }

  @override
  Widget build(BuildContext context) {
    final majorCount = _roads.where((r) => r.tier == 1).length;
    final minorCount = _roads.where((r) => r.tier == 2).length;
    final streetCount = _roads.where((r) => r.tier == 3).length;

    final concreteCount = widget.incidents
        .where((i) => i.roadType == RoadDamageCatalog.concreteRoad)
        .length;
    final asphaltCount = widget.incidents
        .where((i) => i.roadType == RoadDamageCatalog.asphaltRoad)
        .length;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Roxas Road Infrastructure',
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navyDark,
                    ),
                  ),
                  Text(
                    'Official Municipality of Roxas mapped road network segments and pavement distress inventory.',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      color: AppColors.mutedSlate,
                    ),
                  ),
                ],
              ),
            ),
            ElevatedButton.icon(
              onPressed: widget.onOpenMap,
              icon: const Icon(Icons.map_outlined, size: 18),
              label: const Text('Inspect on Map'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 700;
            final cards = [
              AdminKpiCard(
                value: '$majorCount',
                label: 'Major Highways',
                icon: Icons.edit_road_rounded,
                accentColor: AppColors.primaryOrange,
                trendText: 'Tier 1',
              ),
              AdminKpiCard(
                value: '$minorCount',
                label: 'Minor / Collector Roads',
                icon: Icons.alt_route_rounded,
                accentColor: const Color(0xFFF59E0B),
                trendText: 'Tier 2',
              ),
              AdminKpiCard(
                value: '$streetCount',
                label: 'Local Streets & Brgy Roads',
                icon: Icons.signpost_rounded,
                accentColor: const Color(0xFF3B82F6),
                trendText: 'Tier 3',
              ),
            ];
            if (wide) {
              return Row(
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[1]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[2]),
                ],
              );
            }
            return Column(
              children: [
                cards[0],
                const SizedBox(height: 10),
                cards[1],
                const SizedBox(height: 10),
                cards[2],
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        SoftCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Reported Surface Types',
                style: GoogleFonts.poppins(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navyDark,
                ),
              ),
              const SizedBox(height: 12),
              _ProgressBreakdownRow(
                label: RoadDamageCatalog.concreteRoad,
                count: concreteCount,
                total: widget.incidents.isEmpty ? 1 : widget.incidents.length,
                color: AppColors.navyDark,
              ),
              const SizedBox(height: 12),
              _ProgressBreakdownRow(
                label: RoadDamageCatalog.asphaltRoad,
                count: asphaltCount,
                total: widget.incidents.isEmpty ? 1 : widget.incidents.length,
                color: AppColors.primaryOrange,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SoftCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Covered Barangays (${RoxasMapConfig.barangays.length})',
                style: GoogleFonts.poppins(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navyDark,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: RoxasMapConfig.barangays.map((b) {
                  final count = widget.incidents
                      .where(
                        (i) =>
                            i.reporterBarangay.toLowerCase().contains(b.toLowerCase()),
                      )
                      .length;
                  return Chip(
                    backgroundColor: AppColors.softOffWhite,
                    side: const BorderSide(color: AppColors.subtleBorder),
                    label: Text(
                      count > 0 ? '$b ($count)' : b,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.charcoal,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class AdminAnalyticsTab extends StatelessWidget {
  final List<IncidentModel> incidents;

  const AdminAnalyticsTab({super.key, required this.incidents});

  @override
  Widget build(BuildContext context) {
    final total = incidents.length;
    final immediate = incidents
        .where((e) => e.priorityCategory == RoadDamageCatalog.catImmediateAction)
        .length;
    final inspection = incidents
        .where((e) => e.priorityCategory == RoadDamageCatalog.catFieldInspection)
        .length;
    final monitoring = incidents
        .where((e) => e.priorityCategory == RoadDamageCatalog.catMonitoring)
        .length;
    final resolved = incidents.where((e) => e.status == 'resolved').length;
    final resolutionRate = total == 0 ? 0 : ((resolved / total) * 100).round();

    final Map<String, int> byDamage = {};
    for (final inc in incidents) {
      final key = inc.damageType ?? inc.category;
      byDamage[key] = (byDamage[key] ?? 0) + 1;
    }
    final sortedDamage = byDamage.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Infrastructure Analytics',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.navyDark,
          ),
        ),
        Text(
          'Categorized road condition breakdown for Roxas, Oriental Mindoro.',
          style: GoogleFonts.inter(fontSize: 13, color: AppColors.mutedSlate),
        ),
        const SizedBox(height: 16),
        SoftCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Priority Tier Breakdown',
                    style: GoogleFonts.poppins(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navyDark,
                    ),
                  ),
                  Text(
                    'Resolution Rate: $resolutionRate%',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AdminTierColors.monitoringGreen,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _ProgressBreakdownRow(
                label: 'Immediate Action',
                count: immediate,
                total: total == 0 ? 1 : total,
                color: AdminTierColors.immediateRed,
              ),
              const SizedBox(height: 12),
              _ProgressBreakdownRow(
                label: 'For Field Inspection',
                count: inspection,
                total: total == 0 ? 1 : total,
                color: const Color(0xFFF59E0B),
              ),
              const SizedBox(height: 12),
              _ProgressBreakdownRow(
                label: 'For Monitoring',
                count: monitoring,
                total: total == 0 ? 1 : total,
                color: AdminTierColors.monitoringGreen,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SoftCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Top Reported Damage Types',
                style: GoogleFonts.poppins(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navyDark,
                ),
              ),
              const SizedBox(height: 12),
              if (sortedDamage.isEmpty)
                Text(
                  'No damage data recorded yet.',
                  style: GoogleFonts.inter(color: AppColors.mutedSlate),
                )
              else
                ...sortedDamage.take(6).map(
                      (entry) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ProgressBreakdownRow(
                          label: entry.key,
                          count: entry.value,
                          total: total == 0 ? 1 : total,
                          color: AppColors.primaryOrange,
                        ),
                      ),
                    ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProgressBreakdownRow extends StatelessWidget {
  final String label;
  final int count;
  final int total;
  final Color color;

  const _ProgressBreakdownRow({
    required this.label,
    required this.count,
    required this.total,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final ratio = (count / total).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.charcoal,
              ),
            ),
            Text(
              '$count',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 8,
            backgroundColor: AppColors.softOffWhite,
            color: color,
          ),
        ),
      ],
    );
  }
}
