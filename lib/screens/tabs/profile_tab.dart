import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/app_theme.dart';
import '../../core/brand_widgets.dart';
import '../../core/responsive_layout.dart';
import '../../models/incident_model.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/socket_service.dart';
import '../auth/forgot_password_screen.dart';
import '../auth/login_screen.dart';

class ProfileTab extends StatefulWidget {
  final UserModel user;

  const ProfileTab({super.key, required this.user});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  bool get _isAdmin => widget.user.role == 'admin';

  void _showAccountDetails() {
    ResponsiveLayout.showAdaptiveSheet(
      context: context,
      maxDialogWidth: 520,
      builder: (_) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Verified Account Details',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.charcoal,
                  ),
                ),
                const SizedBox(height: 16),
                _DetailRow(label: 'Full Name', value: widget.user.fullName),
                _DetailRow(label: 'Email', value: widget.user.email),
                _DetailRow(label: 'Mobile Number', value: widget.user.phone),
                _DetailRow(label: 'Barangay', value: widget.user.barangay),
                _DetailRow(label: 'Address', value: widget.user.address),
                _DetailRow(label: 'Verified ID Type', value: widget.user.idType),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showPrioritizationFormulaSettings() {
    ResponsiveLayout.showAdaptiveSheet(
      context: context,
      maxDialogWidth: 640,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.86,
          minChildSize: 0.55,
          maxChildSize: 0.94,
          expand: false,
          builder: (_, scrollCtrl) {
            return ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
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
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primaryOrange.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.calculate_rounded,
                        color: AppColors.primaryOrange,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Prioritization & VCI Formula',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.charcoal,
                            ),
                          ),
                          Text(
                            'Admin categorization formula & weight factor reference',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: AppColors.mutedSlate,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Color-coded Priority Categories
                Text(
                  'Priority Categories',
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.charcoal,
                  ),
                ),
                const SizedBox(height: 8),
                const _TierLegendTile(
                  title: 'Immediate Action (Red)',
                  range: 'P ≥ 70',
                  color: Color(0xFFDC2626),
                  bgColor: Color(0xFFFEE2E2),
                ),
                const SizedBox(height: 8),
                const _TierLegendTile(
                  title: 'For Field Inspection (Yellow)',
                  range: '40 ≤ P < 70',
                  color: Color(0xFFD97706),
                  bgColor: Color(0xFFFEF3C7),
                ),
                const SizedBox(height: 8),
                const _TierLegendTile(
                  title: 'For Monitoring (Green)',
                  range: 'P < 40',
                  color: Color(0xFF059669),
                  bgColor: Color(0xFFD1FAE5),
                ),
                const SizedBox(height: 18),

                // Formulas box
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F1117),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '1. Prioritization Formula',
                        style: GoogleFonts.inter(
                          color: AppColors.primaryOrange,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'P = 0.30(100 − VCI) + 0.25(TV) + 0.15(RF) + 0.15(CA) + 0.15(EI)',
                        style: GoogleFonts.inter(
                          color: AppColors.pureWhite,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '2. Surface Distress Weighted Factor (SDwf)',
                        style: GoogleFonts.inter(
                          color: AppColors.primaryOrange,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'SDwf = Entered Length or Width Measure × Weight Factor',
                        style: GoogleFonts.inter(
                          color: AppColors.pureWhite,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '3. Overall VCI Formula',
                        style: GoogleFonts.inter(
                          color: AppColors.primaryOrange,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'VCI = max(0, 100 × (1 − √(1 − ((100 − min(300, SDwf) / 3) / 100)²)))',
                        style: GoogleFonts.inter(
                          color: AppColors.pureWhite,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Asphalt VCI Weight Factors Table
                Text(
                  'Asphalt Road Distress Weight Factors',
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.charcoal,
                  ),
                ),
                const SizedBox(height: 8),
                _WeightFactorTable(
                  factors: RoadDamageCatalog.asphaltWeightFactors,
                ),
                const SizedBox(height: 18),

                // Concrete VCI Weight Factors Table
                Text(
                  'Concrete Road VCI Distress Weight Factors',
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.charcoal,
                  ),
                ),
                const SizedBox(height: 8),
                _WeightFactorTable(
                  factors: RoadDamageCatalog.concreteWeightFactors,
                ),
                const SizedBox(height: 18),
                PrimaryButton(
                  label: 'Close',
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _signOut() async {
    SocketService.instance.disconnect();
    await AuthService.instance.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final initials = widget.user.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s[0].toUpperCase())
        .join();

    return Scaffold(
      backgroundColor: AppColors.softOffWhite,
      appBar: AppBar(
        backgroundColor: AppColors.pureWhite,
        title: Text(
          _isAdmin ? 'Admin Settings' : 'Profile',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.charcoal,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: ResponsiveLayout.pagePadding(context),
        child: ResponsiveLayout.constrain(
          maxWidth: 740,
          child: Column(
            children: [
          SoftCard(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: AppColors.primaryOrange.withValues(alpha: 0.14),
                  child: Text(
                    initials.isEmpty ? 'R' : initials,
                    style: GoogleFonts.poppins(
                      color: AppColors.primaryOrange,
                      fontWeight: FontWeight.w700,
                      fontSize: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.user.fullName,
                        style: GoogleFonts.poppins(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.charcoal,
                        ),
                      ),
                      Text(
                        widget.user.email,
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          color: AppColors.mutedSlate,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.statusResolvedBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.verified_rounded,
                                  color: AppColors.statusResolved,
                                  size: 13,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    _isAdmin
                                        ? 'Admin Engineering'
                                        : 'Verified Resident',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      color: AppColors.statusResolved,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.inputFill,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              widget.user.barangay,
                              style: GoogleFonts.inter(
                                color: AppColors.charcoal,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SoftCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                if (_isAdmin) ...[
                  _SettingsTile(
                    icon: Icons.calculate_outlined,
                    title: 'Prioritization & VCI Formula',
                    subtitle:
                        'View VCI formula, distress weight factors & priority tiers',
                    onTap: _showPrioritizationFormulaSettings,
                  ),
                  const Divider(height: 1, color: AppColors.subtleBorder),
                ],
                _SettingsTile(
                  icon: Icons.person_outline_rounded,
                  title: 'Account Details',
                  subtitle: '${widget.user.phone} · ${widget.user.idType}',
                  onTap: _showAccountDetails,
                ),
                const Divider(height: 1, color: AppColors.subtleBorder),
                _SettingsTile(
                  icon: Icons.description_outlined,
                  title: 'Terms of Service & Privacy Policy',
                  subtitle: 'Review citizen reporting consent & data policy',
                  onTap: () => showTermsConsentModal(context, readOnly: true),
                ),
                const Divider(height: 1, color: AppColors.subtleBorder),
                _SettingsTile(
                  icon: Icons.lock_reset_rounded,
                  title: 'Change Password',
                  subtitle: 'Reset password via 6-digit email OTP',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ForgotPasswordScreen(
                          initialEmail: widget.user.email,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          SecondaryButton(
            label: 'Sign Out',
            icon: Icons.logout_rounded,
            textColor: AppColors.statusRejected,
            onPressed: _signOut,
          ),
          const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _TierLegendTile extends StatelessWidget {
  final String title;
  final String range;
  final Color color;
  final Color bgColor;

  const _TierLegendTile({
    required this.title,
    required this.range,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
          Text(
            range,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _WeightFactorTable extends StatelessWidget {
  final Map<String, double> factors;

  const _WeightFactorTable({required this.factors});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.subtleBorder),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: const BoxDecoration(
              color: AppColors.softOffWhite,
              borderRadius: BorderRadius.vertical(top: Radius.circular(11)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Distress',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.charcoal,
                  ),
                ),
                Text(
                  'Weight Factor',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.charcoal,
                  ),
                ),
              ],
            ),
          ),
          ...factors.entries.map((entry) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: AppColors.subtleBorder, width: 0.8),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      entry.key,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: AppColors.charcoal,
                      ),
                    ),
                  ),
                  Text(
                    '${entry.value}',
                    style: GoogleFonts.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryOrange,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: AppColors.primaryOrange.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, color: AppColors.primaryOrange, size: 20),
      ),
      title: Text(
        title,
        style: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.charcoal,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.inter(
          fontSize: 12,
          color: AppColors.mutedSlate,
        ),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppColors.placeholderGray,
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 115,
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.mutedSlate,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.charcoal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
