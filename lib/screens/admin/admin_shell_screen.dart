import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/api_config.dart';
import '../../core/app_theme.dart';
import '../../core/brand_widgets.dart';
import '../../core/responsive_layout.dart';
import '../../models/incident_model.dart';
import '../../models/user_model.dart';
import '../../services/incident_service.dart';
import '../../services/socket_service.dart';
import '../tabs/map_tab.dart';
import '../tabs/profile_tab.dart';
import 'admin_dashboard_widgets.dart';
import 'admin_secondary_tabs.dart';

class AdminShellScreen extends StatefulWidget {
  final UserModel initialUser;

  const AdminShellScreen({super.key, required this.initialUser});

  @override
  State<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends State<AdminShellScreen> {
  int _currentIndex = 0;
  List<IncidentModel> _allIncidents = [];
  List<UserModel> _allUsers = [];
  bool _loading = true;
  bool _loadingUsers = false;
  bool _openMapReportFlow = false;
  String _selectedPriorityFilter = 'All';
  String _selectedStatusFilter = 'All';
  String _reportSearchQuery = '';
  String _selectedChartRange = '30D';

  final List<StreamSubscription<dynamic>> _subs = [];
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    _loadAdminData();
    _loadAdminUsers();
    _setupRealtime();
  }

  Future<void> _loadAdminData() async {
    setState(() => _loading = true);
    try {
      final list = await IncidentService.instance.fetchAdminIncidents();
      if (!mounted) return;
      setState(() => _allIncidents = list);
    } catch (_) {
      // Keep existing list on transient error
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadAdminUsers() async {
    setState(() => _loadingUsers = true);
    try {
      final list = await IncidentService.instance.fetchAdminUsers();
      if (!mounted) return;
      setState(() => _allUsers = list);
    } catch (_) {
      // Non-fatal if offline or test environment
    } finally {
      if (mounted) setState(() => _loadingUsers = false);
    }
  }

  Future<void> _handleUpdateUserStatus(UserModel user, String nextStatus) async {
    try {
      final updated = await IncidentService.instance.updateAdminUserStatus(
        id: user.id,
        status: nextStatus,
      );
      if (!mounted) return;
      setState(() {
        final idx = _allUsers.indexWhere((e) => e.id == updated.id);
        if (idx != -1) {
          _allUsers = [..._allUsers]..[idx] = updated;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${updated.fullName} marked as ${updated.status}.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update user status: $e')),
      );
    }
  }

  Future<void> _setupRealtime() async {
    await SocketService.instance.connect();
    _subs.add(
      SocketService.instance.onIncidentNew.listen((incident) {
        if (!mounted) return;
        setState(() {
          _allIncidents = _upsert(_allIncidents, incident);
        });
      }),
    );
    _subs.add(
      SocketService.instance.onIncidentUpdated.listen((incident) {
        if (!mounted) return;
        setState(() {
          _allIncidents = _upsert(_allIncidents, incident);
        });
      }),
    );
  }

  List<IncidentModel> _upsert(List<IncidentModel> list, IncidentModel item) {
    final idx = list.indexWhere((e) => e.id == item.id);
    final updated = idx == -1 ? [item, ...list] : [...list]..[idx] = item;
    updated.sort(
      (a, b) => (b.priorityScore ?? 0).compareTo(a.priorityScore ?? 0),
    );
    return updated;
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  void _openAdminEvaluationSheet(IncidentModel item) async {
    final updated = await ResponsiveLayout.showAdaptiveSheet<IncidentModel>(
      context: context,
      maxDialogWidth: 620,
      builder: (_) => _AdminReportEvaluationSheet(incident: item),
    );
    if (updated != null && mounted) {
      setState(() {
        _allIncidents = _upsert(_allIncidents, updated);
      });
    }
  }

  String _dateRangeLabel() {
    final now = DateTime.now();
    final days = switch (_selectedChartRange) {
      '7D' => 7,
      '90D' => 90,
      '1Y' => 365,
      _ => 30,
    };
    final start = now.subtract(Duration(days: days));
    final fmt = DateFormat('MMM d');
    return '${fmt.format(start)} – ${DateFormat('MMM d, y').format(now)}';
  }

  List<SidebarNavItem> _navItems() {
    final urgentCount = _allIncidents
        .where((e) => e.priorityCategory == RoadDamageCatalog.catImmediateAction)
        .length;

    return [
      const SidebarNavItem(
        label: 'Dashboard',
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
      ),
      SidebarNavItem(
        label: 'Reports',
        icon: Icons.description_outlined,
        selectedIcon: Icons.description_rounded,
        badgeCount: urgentCount > 0 ? urgentCount : _allIncidents.length,
      ),
      const SidebarNavItem(
        label: 'Map',
        icon: Icons.location_on_outlined,
        selectedIcon: Icons.location_on_rounded,
      ),
      const SidebarNavItem(
        label: 'Users',
        icon: Icons.group_outlined,
        selectedIcon: Icons.group_rounded,
      ),
      const SidebarNavItem(
        label: 'Infrastructure',
        icon: Icons.add_road_rounded,
        selectedIcon: Icons.add_road_rounded,
      ),
      const SidebarNavItem(
        label: 'Analytics',
        icon: Icons.bar_chart_rounded,
        selectedIcon: Icons.bar_chart_rounded,
      ),
      const SidebarNavItem(
        label: 'Settings',
        icon: Icons.settings_outlined,
        selectedIcon: Icons.settings_rounded,
      ),
    ];
  }

  Widget _buildSidebar({bool closeDrawerOnSelect = false}) {
    return AppSidebar(
      selectedIndex: _currentIndex,
      onSelect: (idx) {
        setState(() => _currentIndex = idx);
        if (closeDrawerOnSelect && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      },
      subtitle: 'Admin Panel',
      subtitleIcon: Icons.workspace_premium_rounded,
      subtitleColor: const Color(0xFFFBBF24),
      promoTitle: 'Bantay Roxas,\nBantay Mindoro',
      promoIcon: Icons.verified_user_rounded,
      promoIconColor: const Color(0xFF10B981),
      promoIconBg: const Color(0x2410B981),
      items: _navItems(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final formFactor = ResponsiveLayout.of(context);
    final isPhone = formFactor == DeviceFormFactor.phone;

    final bodyContent = Column(
      children: [
        _buildTopBar(showMenuButton: isPhone),
        Expanded(
          child: IndexedStack(
            index: _currentIndex,
            children: [
              _buildDashboardTab(),
              _buildPrioritizedReportsTab(),
              MapTab(
                liveIncidents: _allIncidents,
                openReportFlow: _openMapReportFlow,
                onConsumeReportFlow: () {
                  if (_openMapReportFlow) {
                    setState(() => _openMapReportFlow = false);
                  }
                },
                onReportIssueTap: () => setState(() => _currentIndex = 1),
                onIncidentCreated: (inc) {
                  setState(() => _allIncidents = _upsert(_allIncidents, inc));
                },
              ),
              AdminUsersTab(
                users: _allUsers,
                loading: _loadingUsers,
                onRefresh: _loadAdminUsers,
                onUpdateStatus: _handleUpdateUserStatus,
              ),
              AdminInfrastructureTab(
                incidents: _allIncidents,
                onOpenMap: () => setState(() => _currentIndex = 2),
              ),
              AdminAnalyticsTab(incidents: _allIncidents),
              ProfileTab(user: widget.initialUser),
            ],
          ),
        ),
      ],
    );

    if (formFactor == DeviceFormFactor.laptop) {
      return Scaffold(
        backgroundColor: AppColors.softOffWhite,
        body: Row(
          children: [
            _buildSidebar(),
            Expanded(child: bodyContent),
          ],
        ),
      );
    }

    if (formFactor == DeviceFormFactor.tablet) {
      return Scaffold(
        backgroundColor: AppColors.softOffWhite,
        body: Row(
          children: [
            AppNavigationRail(
              selectedIndex: _currentIndex,
              onSelect: (idx) => setState(() => _currentIndex = idx),
              items: _navItems(),
            ),
            Expanded(child: bodyContent),
          ],
        ),
      );
    }

    final compactSelected = switch (_currentIndex) {
      0 => 0,
      1 => 1,
      2 => 2,
      _ => 3,
    };

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.softOffWhite,
      drawer: Drawer(
        width: 240,
        backgroundColor: AppColors.navyDark,
        child: _buildSidebar(closeDrawerOnSelect: true),
      ),
      body: bodyContent,
      bottomNavigationBar: NavigationBar(
        selectedIndex: compactSelected,
        onDestinationSelected: (idx) {
          setState(() {
            _currentIndex = switch (idx) {
              0 => 0,
              1 => 1,
              2 => 2,
              _ => 6,
            };
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.description_outlined),
            selectedIcon: Icon(Icons.description_rounded),
            label: 'Reports',
          ),
          NavigationDestination(
            icon: Icon(Icons.location_on_outlined),
            selectedIcon: Icon(Icons.location_on_rounded),
            label: 'Map',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'Settings',
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar({required bool showMenuButton}) {
    final urgentCount = _allIncidents
        .where((e) => e.priorityCategory == RoadDamageCatalog.catImmediateAction)
        .length;

    return Container(
      height: 62,
      padding: EdgeInsets.symmetric(horizontal: showMenuButton ? 12 : 20),
      decoration: const BoxDecoration(
        color: AppColors.pureWhite,
        border: Border(
          bottom: BorderSide(color: AppColors.subtleBorder),
        ),
      ),
      child: Row(
        children: [
          if (showMenuButton)
            IconButton(
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              icon: const Icon(Icons.menu_rounded, color: AppColors.navyDark),
              tooltip: 'Admin Menu',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
            ),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: InfraksyonLogo(fontSize: showMenuButton ? 18 : 21),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.navyDark,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Admin',
                      style: GoogleFonts.inter(
                        color: AppColors.pureWhite,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: () {
              _loadAdminData();
              _loadAdminUsers();
            },
            icon: const Icon(Icons.refresh_rounded, color: AppColors.mutedSlate),
            tooltip: 'Sync data',
            visualDensity: showMenuButton ? VisualDensity.compact : VisualDensity.standard,
          ),
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                onPressed: () => setState(() => _currentIndex = 1),
                icon: const Icon(
                  Icons.notifications_rounded,
                  color: AppColors.navyDark,
                ),
                tooltip: 'Prioritized Reports',
                visualDensity: showMenuButton ? VisualDensity.compact : VisualDensity.standard,
              ),
              if (urgentCount > 0)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: AdminTierColors.immediateRed,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$urgentCount',
                      style: GoogleFonts.inter(
                        color: AppColors.pureWhite,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDashboardTab() {
    final totalReports = _allIncidents.length;
    final resolvedCount =
        _allIncidents.where((e) => e.status == 'resolved').length;
    final pendingCount =
        _allIncidents.where((e) => e.status != 'resolved').length;
    final usersCount = _allUsers.length;

    final immediateCount = _allIncidents
        .where((e) => e.priorityCategory == RoadDamageCatalog.catImmediateAction)
        .length;
    final inspectionCount = _allIncidents
        .where((e) => e.priorityCategory == RoadDamageCatalog.catFieldInspection)
        .length;
    final monitoringCount = _allIncidents
        .where((e) => e.priorityCategory == RoadDamageCatalog.catMonitoring)
        .length;

    final first = widget.initialUser.firstName;
    final displayAdminName =
        (first == 'infrAksyon' || first == 'City') ? 'Admin' : first;

    return RefreshIndicator(
      color: AppColors.primaryOrange,
      onRefresh: () async {
        await Future.wait([_loadAdminData(), _loadAdminUsers()]);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
        children: [
          // Welcome row + Date Range selector
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 12,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Welcome back, $displayAdminName!',
                    style: GoogleFonts.poppins(
                      fontSize: 25,
                      fontWeight: FontWeight.w700,
                      color: AppColors.navyDark,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    "Here's the latest overview of Roxas Infrastructure and Reports.",
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      color: AppColors.mutedSlate,
                    ),
                  ),
                ],
              ),
              PopupMenuButton<String>(
                onSelected: (v) => setState(() => _selectedChartRange = v),
                itemBuilder: (_) => ReportsOverviewChartCard.ranges
                    .map(
                      (r) => PopupMenuItem(
                        value: r,
                        child: Text('Last $r'),
                      ),
                    )
                    .toList(),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.pureWhite,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.subtleBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 15,
                        color: AppColors.navyDark,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _dateRangeLabel(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.navyDark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 17,
                        color: AppColors.mutedSlate,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // 4 KPI Cards Row
          LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final cards = [
                AdminKpiCard(
                  value: '$totalReports',
                  label: 'Total Reports',
                  icon: Icons.warning_rounded,
                  accentColor: AdminTierColors.immediateRed,
                  trendText: '$immediateCount Urgent',
                  trendPositive: immediateCount == 0,
                  onTap: () => setState(() => _currentIndex = 1),
                ),
                AdminKpiCard(
                  value: '$resolvedCount',
                  label: 'Resolved',
                  icon: Icons.check_rounded,
                  accentColor: const Color(0xFF10B981),
                  trendText: totalReports == 0
                      ? '0%'
                      : '${((resolvedCount / totalReports) * 100).round()}%',
                  trendPositive: true,
                  onTap: () => setState(() => _currentIndex = 1),
                ),
                AdminKpiCard(
                  value: '$pendingCount',
                  label: 'Pending',
                  icon: Icons.access_time_filled_rounded,
                  accentColor: AppColors.primaryOrange,
                  trendText: '$inspectionCount Inspect',
                  trendPositive: false,
                  onTap: () => setState(() => _currentIndex = 1),
                ),
                AdminKpiCard(
                  value: '$usersCount',
                  label: 'Registered Users',
                  icon: Icons.group_rounded,
                  accentColor: const Color(0xFF4F46E5),
                  trendText:
                      '${_allUsers.where((u) => u.status == 'pending').length} Pending',
                  trendPositive: true,
                  onTap: () => setState(() => _currentIndex = 3),
                ),
              ];

              if (w >= 960) {
                return Row(
                  children: [
                    for (int i = 0; i < cards.length; i++) ...[
                      Expanded(child: cards[i]),
                      if (i < cards.length - 1) const SizedBox(width: 14),
                    ],
                  ],
                );
              }
              if (w >= 540) {
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: cards[0]),
                        const SizedBox(width: 12),
                        Expanded(child: cards[1]),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: cards[2]),
                        const SizedBox(width: 12),
                        Expanded(child: cards[3]),
                      ],
                    ),
                  ],
                );
              }
              return Column(
                children: [
                  for (int i = 0; i < cards.length; i++) ...[
                    cards[i],
                    if (i < cards.length - 1) const SizedBox(height: 10),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Middle Row: Reports Overview Chart + Report Distribution Map
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              final chartCard = ReportsOverviewChartCard(
                incidents: _allIncidents,
                selectedRange: _selectedChartRange,
                onRangeChanged: (r) => setState(() => _selectedChartRange = r),
              );
              final distCard = ReportDistributionCard(
                incidents: _allIncidents,
                immediateCount: immediateCount,
                inspectionCount: inspectionCount,
                monitoringCount: monitoringCount,
                onOpenMap: () => setState(() => _currentIndex = 2),
              );

              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: chartCard),
                    const SizedBox(width: 16),
                    Expanded(flex: 2, child: distCard),
                  ],
                );
              }
              return Column(
                children: [
                  chartCard,
                  const SizedBox(height: 14),
                  distCard,
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Bottom Row: Recent Reports Table + Quick Actions Grid
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              final recentCard = RecentReportsTableCard(
                incidents: _allIncidents,
                onViewAll: () => setState(() => _currentIndex = 1),
                onSelectIncident: _openAdminEvaluationSheet,
              );
              final actionsCard = AdminQuickActionsCard(
                onViewMap: () => setState(() => _currentIndex = 2),
                onAddReport: () => setState(() {
                  _openMapReportFlow = true;
                  _currentIndex = 2;
                }),
                onManageUsers: () => setState(() => _currentIndex = 3),
                onManageInfrastructure: () => setState(() => _currentIndex = 4),
              );

              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 19, child: recentCard),
                    const SizedBox(width: 16),
                    Expanded(flex: 10, child: actionsCard),
                  ],
                );
              }
              return Column(
                children: [
                  recentCard,
                  const SizedBox(height: 14),
                  actionsCard,
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPrioritizedReportsTab() {
    final immediateCount = _allIncidents
        .where((e) => e.priorityCategory == RoadDamageCatalog.catImmediateAction)
        .length;
    final inspectionCount = _allIncidents
        .where((e) => e.priorityCategory == RoadDamageCatalog.catFieldInspection)
        .length;
    final monitoringCount = _allIncidents
        .where((e) => e.priorityCategory == RoadDamageCatalog.catMonitoring)
        .length;

    final q = _reportSearchQuery.trim().toLowerCase();
    final filtered = _allIncidents.where((e) {
      final matchesPriority = _selectedPriorityFilter == 'All' ||
          e.priorityCategory == _selectedPriorityFilter;
      final matchesStatus = _selectedStatusFilter == 'All' ||
          e.status.toLowerCase() == _selectedStatusFilter.toLowerCase();
      final matchesQuery = q.isEmpty ||
          e.reporterBarangay.toLowerCase().contains(q) ||
          e.reporterName.toLowerCase().contains(q) ||
          (e.damageType ?? '').toLowerCase().contains(q) ||
          (e.distressType ?? '').toLowerCase().contains(q) ||
          e.description.toLowerCase().contains(q);
      return matchesPriority && matchesStatus && matchesQuery;
    }).toList();

    return RefreshIndicator(
      color: AppColors.primaryOrange,
      onRefresh: _loadAdminData,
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
                      'Prioritized Road Reports',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navyDark,
                      ),
                    ),
                    Text(
                      'Categorized by Immediate Action (Red), Field Inspection (Yellow), and Monitoring (Green).',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        color: AppColors.mutedSlate,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                onPressed: _loadAdminData,
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'Refresh reports',
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 3 Color-Coded Priority Summary Cards (Red / Yellow / Green)
          Row(
            children: [
              Expanded(
                child: _PriorityTierSummaryCard(
                  title: 'Immediate Action',
                  badgeText: 'URGENT',
                  count: immediateCount,
                  fgColor: AdminTierColors.immediateRed,
                  bgColor: AdminTierColors.immediateRedBg,
                  borderColor: AdminTierColors.immediateRed,
                  selected: _selectedPriorityFilter ==
                      RoadDamageCatalog.catImmediateAction,
                  onTap: () {
                    setState(() {
                      _selectedPriorityFilter = _selectedPriorityFilter ==
                              RoadDamageCatalog.catImmediateAction
                          ? 'All'
                          : RoadDamageCatalog.catImmediateAction;
                    });
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PriorityTierSummaryCard(
                  title: 'For Field Inspection',
                  badgeText: 'INSPECT',
                  count: inspectionCount,
                  fgColor: AdminTierColors.inspectionYellowText,
                  bgColor: AdminTierColors.inspectionYellowBg,
                  borderColor: const Color(0xFFF59E0B),
                  selected: _selectedPriorityFilter ==
                      RoadDamageCatalog.catFieldInspection,
                  onTap: () {
                    setState(() {
                      _selectedPriorityFilter = _selectedPriorityFilter ==
                              RoadDamageCatalog.catFieldInspection
                          ? 'All'
                          : RoadDamageCatalog.catFieldInspection;
                    });
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PriorityTierSummaryCard(
                  title: 'For Monitoring',
                  badgeText: 'MONITOR',
                  count: monitoringCount,
                  fgColor: AdminTierColors.monitoringGreen,
                  bgColor: AdminTierColors.monitoringGreenBg,
                  borderColor: AdminTierColors.monitoringGreen,
                  selected: _selectedPriorityFilter ==
                      RoadDamageCatalog.catMonitoring,
                  onTap: () {
                    setState(() {
                      _selectedPriorityFilter = _selectedPriorityFilter ==
                              RoadDamageCatalog.catMonitoring
                          ? 'All'
                          : RoadDamageCatalog.catMonitoring;
                    });
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Filter chips + search bar
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 260,
                child: TextField(
                  onChanged: (v) => setState(() => _reportSearchQuery = v),
                  decoration: const InputDecoration(
                    hintText: 'Search barangay, distress, reporter...',
                    prefixIcon: Icon(Icons.search_rounded, size: 19),
                    isDense: true,
                  ),
                ),
              ),
              ...['All', 'Pending', 'Verified', 'Resolved'].map((st) {
                final selected = _selectedStatusFilter == st;
                return ChoiceChip(
                  label: Text(st),
                  selected: selected,
                  onSelected: (_) =>
                      setState(() => _selectedStatusFilter = st),
                  selectedColor: AppColors.primaryOrange,
                  backgroundColor: AppColors.pureWhite,
                  labelStyle: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? AppColors.pureWhite : AppColors.charcoal,
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                'All',
                RoadDamageCatalog.catImmediateAction,
                RoadDamageCatalog.catFieldInspection,
                RoadDamageCatalog.catMonitoring,
              ].map((cat) {
                final selected = _selectedPriorityFilter == cat;
                final activeColor = switch (cat) {
                  RoadDamageCatalog.catImmediateAction =>
                    AdminTierColors.immediateRed,
                  RoadDamageCatalog.catFieldInspection =>
                    const Color(0xFFF59E0B),
                  RoadDamageCatalog.catMonitoring =>
                    AdminTierColors.monitoringGreen,
                  _ => AppColors.navyDark,
                };
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(cat),
                    selected: selected,
                    onSelected: (_) =>
                        setState(() => _selectedPriorityFilter = cat),
                    selectedColor: activeColor,
                    backgroundColor: AppColors.pureWhite,
                    labelStyle: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color:
                          selected ? AppColors.pureWhite : AppColors.charcoal,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),

          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: CircularProgressIndicator(
                  color: AppColors.primaryOrange,
                ),
              ),
            )
          else if (filtered.isEmpty)
            SoftCard(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'No reports in "$_selectedPriorityFilter" category.',
                  style: GoogleFonts.inter(
                    color: AppColors.mutedSlate,
                    fontSize: 13.5,
                  ),
                ),
              ),
            )
          else
            ResponsiveCardGrid(
              tabletColumns: 2,
              laptopColumns: 2,
              spacing: 12,
              children: filtered
                  .map(
                    (item) => _AdminReportCard(
                      incident: item,
                      onTap: () => _openAdminEvaluationSheet(item),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }
}

class _PriorityTierSummaryCard extends StatelessWidget {
  final String title;
  final String badgeText;
  final int count;
  final Color fgColor;
  final Color bgColor;
  final Color borderColor;
  final bool selected;
  final VoidCallback onTap;

  const _PriorityTierSummaryCard({
    required this.title,
    required this.badgeText,
    required this.count,
    required this.fgColor,
    required this.bgColor,
    required this.borderColor,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      border: Border.all(
        color: selected ? borderColor : AppColors.subtleBorder,
        width: selected ? 2 : 1,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: borderColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    badgeText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: fgColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$count',
            style: GoogleFonts.poppins(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.navyDark,
            ),
          ),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: fgColor,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminReportCard extends StatelessWidget {
  final IncidentModel incident;
  final VoidCallback onTap;

  const _AdminReportCard({
    required this.incident,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final (catFg, catBg, catBorder) =
        AdminTierColors.styleFor(incident.priorityCategory);

    final timeSource = incident.capturedAt ?? incident.createdAt;
    final dateText = timeSource != null
        ? DateFormat('MMM d, h:mm a').format(timeSource.toLocal())
        : 'Recent';

    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(15),
      border: Border(
        left: BorderSide(color: catBorder, width: 4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: catBg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: catBorder.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: catBorder,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      incident.priorityCategory,
                      style: GoogleFonts.inter(
                        color: catFg,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              StatusBadge(status: incident.status),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            incident.roadType != null
                ? '${incident.roadType} · ${incident.damageType ?? incident.category}'
                : incident.category,
            style: GoogleFonts.poppins(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: AppColors.navyDark,
            ),
          ),
          if (incident.distressType != null) ...[
            const SizedBox(height: 4),
            Text(
              'Distress: ${incident.distressType}  •  ${incident.quantityMeasure ?? "${incident.measureValue ?? 0} m"}',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.charcoal,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            incident.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              color: AppColors.mutedSlate,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  '${incident.reporterBarangay} · ${incident.reporterName}',
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    color: AppColors.mutedSlate,
                  ),
                ),
              ),
              Text(
                dateText,
                style: GoogleFonts.inter(
                  fontSize: 11.5,
                  color: AppColors.mutedSlate,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AdminReportEvaluationSheet extends StatefulWidget {
  final IncidentModel incident;

  const _AdminReportEvaluationSheet({required this.incident});

  @override
  State<_AdminReportEvaluationSheet> createState() =>
      _AdminReportEvaluationSheetState();
}

class _AdminReportEvaluationSheetState
    extends State<_AdminReportEvaluationSheet> {
  late String _status;
  late String _priorityCategory;
  late final TextEditingController _noteCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _status = widget.incident.status;
    _priorityCategory = widget.incident.priorityCategory;
    _noteCtrl = TextEditingController(text: widget.incident.adminNote ?? '');
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveEvaluation({String? overrideStatus}) async {
    final nextStatus = overrideStatus ?? _status;
    setState(() => _saving = true);
    try {
      final updated = await IncidentService.instance.updateIncidentAdmin(
        id: widget.incident.id,
        status: nextStatus,
        adminNote: _noteCtrl.text.trim(),
        priorityCategory: _priorityCategory,
      );
      if (!mounted) return;
      Navigator.of(context).pop(updated);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update report: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photoUrl = ApiConfig.resolveMediaUrl(widget.incident.photoUrl);
    final (catFg, catBg, catBorder) =
        AdminTierColors.styleFor(_priorityCategory);

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.55,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollCtrl) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.subtleBorder,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: catBg,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: catBorder.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: catBorder,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _priorityCategory,
                          style: GoogleFonts.inter(
                            color: catFg,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  StatusBadge(status: _status),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                widget.incident.roadType != null
                    ? '${widget.incident.roadType} · ${widget.incident.damageType}'
                    : widget.incident.category,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navyDark,
                ),
              ),
              if (widget.incident.distressType != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Distress: ${widget.incident.distressType}  •  ${widget.incident.quantityMeasure ?? "${widget.incident.measureValue ?? 0} m"}',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.charcoal,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (photoUrl != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.network(
                    photoUrl,
                    height: 190,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Text(
                widget.incident.description,
                style: GoogleFonts.inter(
                  fontSize: 13.5,
                  height: 1.5,
                  color: AppColors.charcoal,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Exact GPS: ${widget.incident.latitude.toStringAsFixed(6)}, ${widget.incident.longitude.toStringAsFixed(6)}  •  ${widget.incident.reporterBarangay}',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.mutedSlate,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _noteCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText:
                      'Add official engineering note / dispatch instruction...',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: SecondaryButton(
                      label: 'Verify',
                      icon: Icons.verified_outlined,
                      textColor: AppColors.primaryOrange,
                      onPressed: _saving
                          ? null
                          : () => _saveEvaluation(overrideStatus: 'verified'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SecondaryButton(
                      label: 'Resolve',
                      icon: Icons.check_circle_outline_rounded,
                      textColor: AppColors.statusResolved,
                      onPressed: _saving
                          ? null
                          : () => _saveEvaluation(overrideStatus: 'resolved'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              PrimaryButton(
                label: 'Save Note & Status',
                loading: _saving,
                icon: Icons.save_outlined,
                onPressed: () => _saveEvaluation(),
              ),
            ],
          ),
        );
      },
    );
  }
}
