import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/app_theme.dart';
import '../../core/brand_widgets.dart';
import '../../core/responsive_layout.dart';
import '../../models/alert_model.dart';
import '../../models/notification_model.dart';

class NotificationsTab extends StatelessWidget {
  final List<NotificationModel> notifications;
  final List<AlertModel> alerts;
  final Future<void> Function() onRefresh;
  final Future<void> Function(NotificationModel item) onTapNotification;
  final Future<void> Function() onMarkAllRead;

  const NotificationsTab({
    super.key,
    required this.notifications,
    required this.alerts,
    required this.onRefresh,
    required this.onTapNotification,
    required this.onMarkAllRead,
  });

  @override
  Widget build(BuildContext context) {
    final hasUnread = notifications.any((n) => !n.isRead);

    return Scaffold(
      backgroundColor: AppColors.softOffWhite,
      appBar: AppBar(
        backgroundColor: AppColors.pureWhite,
        title: Text(
          'Notification',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.charcoal,
          ),
        ),
        actions: [
          if (hasUnread)
            TextButton(
              onPressed: onMarkAllRead,
              child: Text(
                'Mark all as read',
                style: GoogleFonts.inter(
                  color: AppColors.primaryOrange,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primaryOrange,
        onRefresh: onRefresh,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 860;
            final personalCol = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'My Report & Account Updates',
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.charcoal,
                  ),
                ),
                const SizedBox(height: 10),
                if (notifications.isEmpty)
                  SoftCard(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Center(
                        child: Text(
                          'No personal notifications yet.',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: AppColors.mutedSlate,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  ...notifications.map((n) {
                    final dateText = n.createdAt != null
                        ? DateFormat('MMM d, h:mm a')
                            .format(n.createdAt!.toLocal())
                        : 'Just now';

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SoftCard(
                        onTap: () => onTapNotification(n),
                        padding: const EdgeInsets.all(15),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: n.isRead
                                      ? AppColors.subtleBorder
                                      : AppColors.primaryOrange,
                                  shape: BoxShape.circle,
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
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.primaryOrange
                                              .withValues(alpha: 0.1),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          n.type == 'account_status'
                                              ? 'Account'
                                              : 'Report Status',
                                          style: GoogleFonts.inter(
                                            color: AppColors.primaryOrange,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        dateText,
                                        style: GoogleFonts.inter(
                                          fontSize: 11,
                                          color: AppColors.mutedSlate,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    n.title,
                                    style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: n.isRead
                                          ? FontWeight.w600
                                          : FontWeight.w700,
                                      color: AppColors.charcoal,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    n.body,
                                    style: GoogleFonts.inter(
                                      fontSize: 12.5,
                                      color: AppColors.mutedSlate,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            );

            final alertsCol = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Public Works & Maintenance Advisories',
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.charcoal,
                  ),
                ),
                const SizedBox(height: 10),
                if (alerts.isEmpty)
                  SoftCard(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Center(
                        child: Text(
                          'No public advisories right now.',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: AppColors.mutedSlate,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  ...alerts.map((alert) {
                    final dateText = alert.createdAt != null
                        ? DateFormat('MMM d, h:mm a')
                            .format(alert.createdAt!.toLocal())
                        : 'Advisory';

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SoftCard(
                        padding: const EdgeInsets.all(15),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.statusPendingBg,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '${alert.severity.toUpperCase()} · ${alert.targetBarangay}',
                                    style: GoogleFonts.inter(
                                      color: AppColors.statusPending,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Text(
                                  dateText,
                                  style: GoogleFonts.inter(
                                    fontSize: 11,
                                    color: AppColors.mutedSlate,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              alert.title,
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.charcoal,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              alert.message,
                              style: GoogleFonts.inter(
                                fontSize: 12.5,
                                color: AppColors.mutedSlate,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            );

            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: ResponsiveLayout.pagePadding(context),
              child: ResponsiveLayout.constrain(
                maxWidth: isWide ? 1160 : 740,
                child: isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: personalCol),
                          const SizedBox(width: 18),
                          Expanded(child: alertsCol),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          personalCol,
                          const SizedBox(height: 16),
                          alertsCol,
                        ],
                      ),
              ),
            );
          },
        ),
      ),
    );
  }
}
