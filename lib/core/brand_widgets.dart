import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_theme.dart';

class AppLogoImage extends StatelessWidget {
  final double size;
  final BorderRadius? borderRadius;

  const AppLogoImage({
    super.key,
    this.size = 56,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.circular(size * 0.22),
      child: Image.asset(
        'assets/images/app_logo.jpg',
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.primaryOrange.withValues(alpha: 0.1),
            borderRadius: borderRadius ?? BorderRadius.circular(size * 0.22),
          ),
          child: Icon(
            Icons.construction_rounded,
            color: AppColors.primaryOrange,
            size: size * 0.5,
          ),
        ),
      ),
    );
  }
}

class SidebarNavItem {
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final int badgeCount;

  const SidebarNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.badgeCount = 0,
  });
}

class AppSidebar extends StatelessWidget {
  final List<SidebarNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final String promoTitle;
  final String footerVersion;
  final String subtitle;
  final IconData? subtitleIcon;
  final Color subtitleColor;
  final IconData promoIcon;
  final Color promoIconColor;
  final Color promoIconBg;

  const AppSidebar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
    this.promoTitle = 'Building Safer\nCommunities',
    this.footerVersion = 'infrAksyon v1.0.0',
    this.subtitle = 'Report · Track · Resolve',
    this.subtitleIcon,
    this.subtitleColor = const Color(0xFF94A3B8),
    this.promoIcon = Icons.engineering_rounded,
    this.promoIconColor = const Color(0xFFFBBF24),
    this.promoIconBg = const Color(0x2EFF6B1A),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 228,
      decoration: const BoxDecoration(
        color: AppColors.navyDark,
        boxShadow: [
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 18,
            offset: Offset(4, 0),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          children: [
            // Brand header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
              child: Column(
                children: [
                  const AppLogoImage(
                    size: 54,
                    borderRadius: BorderRadius.all(Radius.circular(14)),
                  ),
                  const SizedBox(height: 10),
                  const InfraksyonLogo(
                    fontSize: 21,
                    onOrangeBackground: true,
                  ),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (subtitleIcon != null) ...[
                        Icon(subtitleIcon, size: 13, color: subtitleColor),
                        const SizedBox(width: 5),
                      ],
                      Flexible(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            color: subtitleColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(color: Color(0xFF233554), height: 1),
            const SizedBox(height: 14),
            // Navigation Items
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, idx) {
                  final item = items[idx];
                  final selected = idx == selectedIndex;
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => onSelect(idx),
                      borderRadius: BorderRadius.circular(14),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          gradient: selected
                              ? const LinearGradient(
                                  colors: [
                                    AppColors.heroOrangeStart,
                                    AppColors.primaryOrange,
                                  ],
                                )
                              : null,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: selected
                              ? [
                                  BoxShadow(
                                    color: AppColors.primaryOrange
                                        .withValues(alpha: 0.35),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              selected ? item.selectedIcon : item.icon,
                              size: 20,
                              color: selected
                                  ? AppColors.pureWhite
                                  : const Color(0xFFCBD5E1),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 13.5,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: selected
                                      ? AppColors.pureWhite
                                      : const Color(0xFFCBD5E1),
                                ),
                              ),
                            ),
                            if (item.badgeCount > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppColors.pureWhite
                                      : const Color(0xFFEF4444),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${item.badgeCount}',
                                  style: GoogleFonts.inter(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: selected
                                        ? AppColors.primaryOrange
                                        : AppColors.pureWhite,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            // Bottom Promo Card matching reference UI
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF1D3052), Color(0xFF132038)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF2B426B)),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: promoIconBg,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        promoIcon,
                        color: promoIconColor,
                        size: 20,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      promoTitle,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        color: AppColors.pureWhite,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(
                footerVersion,
                style: GoogleFonts.inter(
                  color: const Color(0xFF64748B),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact tablet navigation rail matching [AppSidebar] for 600px–1023px screens.
class AppNavigationRail extends StatelessWidget {
  final List<SidebarNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const AppNavigationRail({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 78,
      decoration: const BoxDecoration(
        color: AppColors.navyDark,
        boxShadow: [
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 14,
            offset: Offset(3, 0),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: AppLogoImage(
                size: 40,
                borderRadius: BorderRadius.all(Radius.circular(11)),
              ),
            ),
            const Divider(color: Color(0xFF233554), height: 1),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, idx) {
                  final item = items[idx];
                  final selected = idx == selectedIndex;
                  return Tooltip(
                    message: item.label,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => onSelect(idx),
                        borderRadius: BorderRadius.circular(14),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(
                            vertical: 10,
                            horizontal: 4,
                          ),
                          decoration: BoxDecoration(
                            gradient: selected
                                ? const LinearGradient(
                                    colors: [
                                      AppColors.heroOrangeStart,
                                      AppColors.primaryOrange,
                                    ],
                                  )
                                : null,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Badge(
                                isLabelVisible: item.badgeCount > 0,
                                backgroundColor: selected
                                    ? AppColors.pureWhite
                                    : const Color(0xFFEF4444),
                                textColor: selected
                                    ? AppColors.primaryOrange
                                    : AppColors.pureWhite,
                                label: Text('${item.badgeCount}'),
                                child: Icon(
                                  selected ? item.selectedIcon : item.icon,
                                  size: 21,
                                  color: selected
                                      ? AppColors.pureWhite
                                      : const Color(0xFFCBD5E1),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.inter(
                                  fontSize: 9.5,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: selected
                                      ? AppColors.pureWhite
                                      : const Color(0xFF94A3B8),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class InfraksyonLogo extends StatelessWidget {
  final double fontSize;
  final bool onOrangeBackground;

  const InfraksyonLogo({
    super.key,
    this.fontSize = 26,
    this.onOrangeBackground = false,
  });

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: GoogleFonts.poppins(
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
        ),
        children: [
          TextSpan(
            text: 'infr',
            style: TextStyle(
              color: onOrangeBackground ? AppColors.pureWhite : AppColors.charcoal,
            ),
          ),
          TextSpan(
            text: 'Aksyon',
            style: TextStyle(
              color: onOrangeBackground
                  ? const Color(0xFFFFE5DA)
                  : AppColors.primaryOrange,
            ),
          ),
        ],
      ),
    );
  }
}

/// Sweeping asymmetric coral-orange curve across the top-left for the Splash screen.
class SplashCurvePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.heroOrangeStart, AppColors.heroOrangeEnd],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height * 0.42));

    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.88, 0)
      ..cubicTo(
        size.width * 0.72,
        size.height * 0.14,
        size.width * 0.36,
        size.height * 0.11,
        size.width * 0.18,
        size.height * 0.25,
      )
      ..cubicTo(
        size.width * 0.08,
        size.height * 0.32,
        size.width * 0.02,
        size.height * 0.33,
        0,
        size.height * 0.34,
      )
      ..close();

    canvas.drawPath(path, paint);

    // Subtle secondary accent wave
    final softPaint = Paint()
      ..color = AppColors.primaryOrange.withValues(alpha: 0.12);
    final softPath = Path()
      ..moveTo(0, size.height * 0.26)
      ..cubicTo(
        size.width * 0.24,
        size.height * 0.22,
        size.width * 0.45,
        size.height * 0.08,
        size.width * 0.96,
        0,
      )
      ..lineTo(size.width * 0.88, 0)
      ..cubicTo(
        size.width * 0.42,
        size.height * 0.06,
        size.width * 0.20,
        size.height * 0.20,
        0,
        size.height * 0.24,
      )
      ..close();
    canvas.drawPath(softPath, softPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class CurvedHeroHeader extends StatelessWidget {
  final Widget child;
  final double height;

  const CurvedHeroHeader({
    super.key,
    required this.child,
    this.height = 220,
  });

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: _BottomCurveClipper(),
      child: Container(
        width: double.infinity,
        height: height,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.heroOrangeStart,
              AppColors.primaryOrange,
              AppColors.heroOrangeEnd,
            ],
          ),
        ),
        child: child,
      ),
    );
  }
}

class _BottomCurveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path()
      ..lineTo(0, size.height - 34)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height + 16,
        size.width,
        size.height - 34,
      )
      ..lineTo(size.width, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Border? border;
  final Color? color;

  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.border,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      decoration: BoxDecoration(
        color: color ?? AppColors.pureWhite,
        borderRadius: BorderRadius.circular(18),
        border: border,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: padding,
      child: Material(
        type: MaterialType.transparency,
        child: child,
      ),
    );

    if (onTap == null) return card;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: card,
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;

  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryOrange,
          disabledBackgroundColor: AppColors.primaryOrange.withValues(alpha: 0.55),
          foregroundColor: AppColors.pureWhite,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: loading
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: AppColors.pureWhite,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 19),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color? textColor;
  final IconData? icon;

  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.textColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedColor = textColor ?? AppColors.charcoal;
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.pureWhite,
          foregroundColor: resolvedColor,
          side: const BorderSide(color: AppColors.subtleBorder),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: GoogleFonts.inter(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 19, color: resolvedColor),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  final String status;

  const StatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final normalized = status.toLowerCase();
    late final Color fg;
    late final Color bg;
    late final String label;

    switch (normalized) {
      case 'verified':
        fg = AppColors.statusVerified;
        bg = AppColors.statusVerifiedBg;
        label = 'Verified';
        break;
      case 'resolved':
        fg = AppColors.statusResolved;
        bg = AppColors.statusResolvedBg;
        label = 'Resolved';
        break;
      case 'rejected':
        fg = AppColors.statusRejected;
        bg = AppColors.statusRejectedBg;
        label = 'Rejected';
        break;
      default:
        fg = AppColors.statusPending;
        bg = AppColors.statusPendingBg;
        label = 'Pending';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: fg,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

Future<bool> showTermsConsentModal(
  BuildContext context, {
  bool readOnly = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: readOnly,
    builder: (ctx) {
      return Dialog(
        backgroundColor: AppColors.pureWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440, maxHeight: 580),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primaryOrange.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.verified_user_outlined,
                        color: AppColors.primaryOrange,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Terms & Data Privacy',
                            style: GoogleFonts.poppins(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.charcoal,
                            ),
                          ),
                          Text(
                            'infrAksyon Citizen Portal',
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
                const SizedBox(height: 16),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.softOffWhite,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: SingleChildScrollView(
                      child: Text(
                        '1. Purpose of Collection\n'
                        'infrAksyon collects your name, contact details, barangay address, '
                        'valid government ID, selfie verification, and incident reports solely '
                        'to verify resident identity and route public infrastructure concerns '
                        '(roads, streetlights, drainage, utilities) to authorized local engineering offices.\n\n'
                        '2. Truthful Reporting\n'
                        'By submitting a report, you certify that uploaded photos, descriptions, '
                        'and pinned GPS locations accurately reflect an actual public infrastructure issue.\n\n'
                        '3. Public Map Visibility\n'
                        'Verified and resolved infrastructure pins (category, barangay, photo, '
                        'and repair status) appear on the community map for transparency. Your phone '
                        'number, street address, and government ID remain strictly confidential.\n\n'
                        '4. Data Protection\n'
                        'Your records are stored securely in compliance with local data privacy standards. '
                        'You may request account updates or closure at any time.',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          height: 1.5,
                          color: AppColors.charcoal,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                if (readOnly)
                  PrimaryButton(
                    label: 'Close',
                    onPressed: () => Navigator.of(ctx).pop(true),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: SecondaryButton(
                          label: 'Decline',
                          onPressed: () => Navigator.of(ctx).pop(false),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: PrimaryButton(
                          label: 'I Agree & Continue',
                          onPressed: () => Navigator.of(ctx).pop(true),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
  return result ?? false;
}
