import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/api_config.dart';
import '../../core/app_theme.dart';
import '../../core/brand_widgets.dart';
import '../../models/alert_model.dart';
import '../../models/incident_model.dart';
import '../../models/notification_model.dart';
import '../../models/user_model.dart';

class HomeTab extends StatelessWidget {
  final UserModel user;
  final List<IncidentModel> myIncidents;
  final List<IncidentModel> liveIncidents;
  final List<AlertModel> alerts;
  final List<NotificationModel> notifications;
  final int unreadCount;
  final Future<void> Function() onRefresh;
  final VoidCallback onReportTap;
  final VoidCallback onOpenMyReports;
  final VoidCallback onOpenNotifications;
  final VoidCallback onOpenMap;
  final VoidCallback onOpenProfile;

  const HomeTab({
    super.key,
    required this.user,
    required this.myIncidents,
    required this.liveIncidents,
    required this.alerts,
    this.notifications = const [],
    this.unreadCount = 0,
    required this.onRefresh,
    required this.onReportTap,
    required this.onOpenMyReports,
    required this.onOpenNotifications,
    required this.onOpenMap,
    required this.onOpenProfile,
  });

  @override
  Widget build(BuildContext context) {
    final pendingCount = myIncidents.where((e) => e.status == 'pending').length;
    final verifiedCount =
        liveIncidents.where((e) => e.status == 'verified').length;
    final resolvedCount =
        liveIncidents.where((e) => e.status == 'resolved').length;

    final initials = user.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s[0].toUpperCase())
        .join();

    final featuredIncident = myIncidents.isNotEmpty
        ? myIncidents.first
        : (liveIncidents.isNotEmpty ? liveIncidents.first : null);

    return Scaffold(
      backgroundColor: AppColors.softOffWhite,
      body: RefreshIndicator(
        color: AppColors.primaryOrange,
        onRefresh: onRefresh,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final isDesktop = width >= 900;
            final isTablet = width >= 620;

            return CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: _buildHeroBanner(
                    context,
                    initials: initials,
                    isCompact: width < 560,
                  ),
                ),
                SliverToBoxAdapter(
                  child: Transform.translate(
                    offset: const Offset(0, -22),
                    child: Container(
                      decoration: const BoxDecoration(
                        color: AppColors.softOffWhite,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(26),
                        ),
                      ),
                      padding: EdgeInsets.fromLTRB(
                        isTablet ? 24 : 16,
                        22,
                        isTablet ? 24 : 16,
                        28,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 4 Stat Cards Row (or 2x2 Grid on small screens)
                          _buildStatsGrid(
                            isDesktop: isDesktop,
                            totalMyReports: myIncidents.length,
                            pendingCount: pendingCount,
                            verifiedCount: verifiedCount,
                            resolvedCount: resolvedCount,
                          ),
                          const SizedBox(height: 24),

                          // Quick Access Section
                          _SectionHeader(
                            title: 'Quick Access',
                            actionLabel: 'View All',
                            onAction: onOpenMap,
                          ),
                          const SizedBox(height: 12),
                          _buildQuickAccessRow(width),
                          const SizedBox(height: 24),

                          // Split Active Report + Recent Activity
                          if (isTablet)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 11,
                                  child: _buildActiveReportSection(
                                    featuredIncident,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  flex: 10,
                                  child: _buildRecentActivitySection(),
                                ),
                              ],
                            )
                          else ...[
                            _buildActiveReportSection(featuredIncident),
                            const SizedBox(height: 22),
                            _buildRecentActivitySection(),
                          ],
                          const SizedBox(height: 22),

                          // Bottom Dark Navy Community Banner
                          _buildBottomBanner(isCompact: width < 620),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeroBanner(
    BuildContext context, {
    required String initials,
    required bool isCompact,
  }) {
    final displayName =
        user.fullName.trim().isNotEmpty ? user.fullName.trim() : user.firstName;

    return SizedBox(
      height: isCompact ? 205 : 215,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/dashboard_hero.jpg',
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Image.asset(
              'assets/images/login_hero.jpg',
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(color: AppColors.navyDark),
            ),
          ),
          // Navy-to-transparent horizontal gradient matching reference UI
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                stops: const [0.0, 0.52, 1.0],
                colors: [
                  AppColors.navyDark.withValues(alpha: 0.94),
                  AppColors.navyDark.withValues(alpha: 0.72),
                  AppColors.navyDark.withValues(alpha: 0.18),
                ],
              ),
            ),
          ),
          // Top-left geometric orange ribbon accent
          Positioned(
            top: 0,
            left: 0,
            child: CustomPaint(
              size: const Size(120, 120),
              painter: _CornerRibbonPainter(),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                isCompact ? 16 : 26,
                14,
                isCompact ? 16 : 26,
                36,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top-right Notification Bell + User Pill
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      GestureDetector(
                        onTap: onOpenNotifications,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.pureWhite.withValues(alpha: 0.94),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.14),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                          child: Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.center,
                            children: [
                              const Icon(
                                Icons.notifications_rounded,
                                color: AppColors.navyDark,
                                size: 20,
                              ),
                              if (unreadCount > 0)
                                Positioned(
                                  top: -2,
                                  right: -2,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1.5,
                                    ),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFEF4444),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      '$unreadCount',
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
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: onOpenProfile,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(5, 4, 10, 4),
                          decoration: BoxDecoration(
                            color: AppColors.pureWhite.withValues(alpha: 0.95),
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.14),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircleAvatar(
                                radius: 15,
                                backgroundColor: AppColors.primaryOrange,
                                child: Text(
                                  initials.isEmpty ? 'U' : initials,
                                  style: GoogleFonts.poppins(
                                    color: AppColors.pureWhite,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: isCompact ? 110 : 170,
                                ),
                                child: Text(
                                  displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    color: AppColors.navyDark,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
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
                  const Spacer(),
                  Text(
                    'Welcome back,',
                    style: GoogleFonts.poppins(
                      color: const Color(0xFFE2E8F0),
                      fontSize: isCompact ? 15 : 17,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$displayName!',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      color: AppColors.pureWhite,
                      fontSize: isCompact ? 24 : 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Report. Track. Resolve. · ${user.barangay}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: const Color(0xFFCBD5E1),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid({
    required bool isDesktop,
    required int totalMyReports,
    required int pendingCount,
    required int verifiedCount,
    required int resolvedCount,
  }) {
    final cards = [
      _StatSummaryCard(
        title: 'Total Reports',
        value: '$totalMyReports',
        subtitle: 'Your submissions',
        icon: Icons.assignment_rounded,
        accentColor: AppColors.navyDark,
        onTap: onOpenMyReports,
      ),
      _StatSummaryCard(
        title: 'Pending Review',
        value: '$pendingCount',
        subtitle: 'Awaiting inspection',
        icon: Icons.pending_actions_rounded,
        accentColor: AppColors.primaryOrange,
        onTap: onOpenMyReports,
      ),
      _StatSummaryCard(
        title: 'Verified Issues',
        value: '$verifiedCount',
        subtitle: 'Live on community map',
        icon: Icons.verified_rounded,
        accentColor: AppColors.navyDark,
        onTap: onOpenMap,
      ),
      _StatSummaryCard(
        title: 'Resolved Works',
        value: '$resolvedCount',
        subtitle: 'Completed repairs',
        icon: Icons.check_circle_rounded,
        accentColor: AppColors.primaryOrange,
        onTap: onOpenMap,
      ),
    ];

    if (isDesktop) {
      return Row(
        children: [
          for (int i = 0; i < cards.length; i++) ...[
            Expanded(child: cards[i]),
            if (i < cards.length - 1) const SizedBox(width: 12),
          ],
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: cards[0]),
            const SizedBox(width: 10),
            Expanded(child: cards[1]),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: cards[2]),
            const SizedBox(width: 10),
            Expanded(child: cards[3]),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickAccessRow(double width) {
    final items = [
      _QuickAccessItem(
        title: 'Live Map',
        subtitle: 'View reported sites',
        icon: Icons.map_rounded,
        iconBg: AppColors.navyDark,
        onTap: onOpenMap,
      ),
      _QuickAccessItem(
        title: 'Report Road',
        subtitle: 'Capture & pin issue',
        icon: Icons.add_a_photo_rounded,
        iconBg: AppColors.primaryOrange,
        onTap: onReportTap,
      ),
      _QuickAccessItem(
        title: 'My Reports',
        subtitle: 'Track status & progress',
        icon: Icons.fact_check_rounded,
        iconBg: AppColors.navyDark,
        onTap: onOpenMyReports,
      ),
      _QuickAccessItem(
        title: 'Advisories',
        subtitle: 'Public works updates',
        icon: Icons.campaign_rounded,
        iconBg: AppColors.primaryOrange,
        onTap: onOpenNotifications,
      ),
      _QuickAccessItem(
        title: 'My Profile',
        subtitle: 'Account & settings',
        icon: Icons.manage_accounts_rounded,
        iconBg: AppColors.navyDark,
        onTap: onOpenProfile,
      ),
    ];

    if (width >= 960) {
      return Row(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            Expanded(child: items[i]),
            if (i < items.length - 1) const SizedBox(width: 10),
          ],
        ],
      );
    }

    return SizedBox(
      height: 82,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, idx) => SizedBox(width: 190, child: items[idx]),
      ),
    );
  }

  Widget _buildActiveReportSection(IncidentModel? featured) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Active Reports',
          actionLabel: 'View All',
          onAction: onOpenMyReports,
        ),
        const SizedBox(height: 12),
        if (featured == null)
          SoftCard(
            onTap: onReportTap,
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: AppColors.primaryOrange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.add_road_rounded,
                    color: AppColors.primaryOrange,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No infrastructure reports yet',
                        style: GoogleFonts.poppins(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.charcoal,
                        ),
                      ),
                      Text(
                        'Tap to report damaged roads, drainage, or streetlights.',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: AppColors.mutedSlate,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          _FeaturedReportCard(
            incident: featured,
            onTap: onOpenMyReports,
          ),
      ],
    );
  }

  Widget _buildRecentActivitySection() {
    final activityItems = <_ActivityEntry>[
      ...notifications.take(3).map(
            (n) => _ActivityEntry(
              title: n.title,
              subtitle: n.body,
              date: n.createdAt,
              icon: Icons.check_circle_rounded,
              iconColor: AppColors.statusResolved,
            ),
          ),
      ...alerts.take(3).map(
            (a) => _ActivityEntry(
              title: a.title,
              subtitle: a.targetBarangay,
              date: a.createdAt,
              icon: Icons.info_rounded,
              iconColor: AppColors.primaryOrange,
            ),
          ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Recent Activity',
          actionLabel: 'View All',
          onAction: onOpenNotifications,
        ),
        const SizedBox(height: 12),
        SoftCard(
          padding: const EdgeInsets.all(14),
          child: activityItems.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: Text(
                      'No recent updates yet.',
                      style: GoogleFonts.inter(
                        color: AppColors.mutedSlate,
                        fontSize: 13,
                      ),
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (int i = 0; i < activityItems.take(3).length; i++) ...[
                      _ActivityRow(entry: activityItems[i]),
                      if (i < activityItems.take(3).length - 1)
                        const Divider(height: 16, color: AppColors.subtleBorder),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildBottomBanner({required bool isCompact}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [AppColors.navyDark, AppColors.navyMid],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.navyDark.withValues(alpha: 0.18),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: isCompact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _bannerTextContent(),
                const SizedBox(height: 14),
                _bannerActionButton(),
              ],
            )
          : Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.public_rounded,
                    color: AppColors.heroOrangeStart,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(child: _bannerTextContent()),
                const SizedBox(width: 14),
                _bannerActionButton(),
              ],
            ),
    );
  }

  Widget _bannerTextContent() {
    return Row(
      children: [
        Container(
          width: 4,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.primaryOrange,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Citizen Action for a Safer Community',
                style: GoogleFonts.poppins(
                  color: AppColors.pureWhite,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Together, we build better and safer infrastructure in ${user.barangay}.',
                style: GoogleFonts.inter(
                  color: const Color(0xFFCBD5E1),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bannerActionButton() {
    return ElevatedButton.icon(
      onPressed: onOpenMap,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primaryOrange,
        foregroundColor: AppColors.pureWhite,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
      ),
      icon: const Icon(Icons.arrow_forward_rounded, size: 17),
      label: Text(
        'Explore Map',
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _CornerRibbonPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p1 = Paint()
      ..color = AppColors.primaryOrange.withValues(alpha: 0.85);
    final path1 = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.65, 0)
      ..lineTo(0, size.height * 0.65)
      ..close();
    canvas.drawPath(path1, p1);

    final p2 = Paint()
      ..color = AppColors.heroOrangeStart.withValues(alpha: 0.45);
    final path2 = Path()
      ..moveTo(size.width * 0.65, 0)
      ..lineTo(size.width * 0.95, 0)
      ..lineTo(0, size.height * 0.95)
      ..lineTo(0, size.height * 0.65)
      ..close();
    canvas.drawPath(path2, p2);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: AppColors.primaryOrange,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.navyDark,
            ),
          ),
        ),
        InkWell(
          onTap: onAction,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  actionLabel,
                  style: GoogleFonts.inter(
                    color: AppColors.primaryOrange,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 3),
                const Icon(
                  Icons.arrow_forward_rounded,
                  size: 14,
                  color: AppColors.primaryOrange,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StatSummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;

  const _StatSummaryCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(15),
      child: Stack(
        children: [
          Positioned(
            right: -6,
            bottom: -6,
            child: Icon(
              icon,
              size: 48,
              color: accentColor.withValues(alpha: 0.06),
            ),
          ),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accentColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppColors.pureWhite, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.mutedSlate,
                      ),
                    ),
                    Text(
                      value,
                      style: GoogleFonts.poppins(
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navyDark,
                        height: 1.15,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        fontSize: 10.5,
                        color: AppColors.statusResolved,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickAccessItem extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconBg;
  final VoidCallback onTap;

  const _QuickAccessItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconBg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: AppColors.pureWhite, size: 21),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navyDark,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    color: AppColors.mutedSlate,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FeaturedReportCard extends StatelessWidget {
  final IncidentModel incident;
  final VoidCallback onTap;

  const _FeaturedReportCard({
    required this.incident,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final photoUrl = ApiConfig.resolveMediaUrl(incident.photoUrl);
    final (double progress, int pct) = switch (incident.status) {
      'resolved' => (1.0, 100),
      'verified' => (0.70, 70),
      'rejected' => (0.15, 15),
      _ => (0.35, 35),
    };
    final dateText = incident.createdAt != null
        ? DateFormat('MMM d, yyyy').format(incident.createdAt!.toLocal())
        : 'Today';

    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: photoUrl != null
                ? Image.network(
                    photoUrl,
                    width: 106,
                    height: 98,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _fallbackThumb(),
                  )
                : _fallbackThumb(),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        incident.roadType != null
                            ? '${incident.roadType} · ${incident.damageType ?? incident.category}'
                            : incident.category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.navyDark,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    StatusBadge(status: incident.status),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_rounded,
                      size: 14,
                      color: AppColors.primaryOrange,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        incident.reporterBarangay,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.mutedSlate,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 7,
                          backgroundColor: AppColors.inputFill,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            incident.status == 'resolved'
                                ? AppColors.statusResolved
                                : AppColors.primaryOrange,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '$pct%',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navyDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.softOffWhite,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 12,
                        color: AppColors.mutedSlate,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Reported: $dateText',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: AppColors.mutedSlate,
                          fontWeight: FontWeight.w600,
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
    );
  }

  Widget _fallbackThumb() {
    return Container(
      width: 106,
      height: 98,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.navyDark, AppColors.navyMid],
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Icon(
        Icons.add_road_rounded,
        color: AppColors.heroOrangeStart,
        size: 34,
      ),
    );
  }
}

class _ActivityEntry {
  final String title;
  final String subtitle;
  final DateTime? date;
  final IconData icon;
  final Color iconColor;

  const _ActivityEntry({
    required this.title,
    required this.subtitle,
    required this.date,
    required this.icon,
    required this.iconColor,
  });
}

class _ActivityRow extends StatelessWidget {
  final _ActivityEntry entry;

  const _ActivityRow({required this.entry});

  @override
  Widget build(BuildContext context) {
    final dateText = entry.date != null
        ? DateFormat('MMM d · h:mm a').format(entry.date!.toLocal())
        : 'Just now';

    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: entry.iconColor.withValues(alpha: 0.14),
            shape: BoxShape.circle,
          ),
          child: Icon(entry.icon, color: entry.iconColor, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.navyDark,
                ),
              ),
              Text(
                '${entry.subtitle} · $dateText',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 11.5,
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
