import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/app_theme.dart';
import '../../core/brand_widgets.dart';
import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/socket_service.dart';
import '../main_shell_screen.dart';
import 'login_screen.dart';

class PendingApprovalScreen extends StatefulWidget {
  final UserModel initialUser;

  const PendingApprovalScreen({super.key, required this.initialUser});

  @override
  State<PendingApprovalScreen> createState() => _PendingApprovalScreenState();
}

class _PendingApprovalScreenState extends State<PendingApprovalScreen> {
  late UserModel _user;
  bool _checking = false;
  StreamSubscription<UserModel>? _userSub;

  @override
  void initState() {
    super.initState();
    _user = widget.initialUser;
    _initRealtime();
  }

  Future<void> _initRealtime() async {
    await SocketService.instance.connect();
    _userSub = SocketService.instance.onUserUpdated.listen((updated) {
      if (!mounted) return;
      setState(() => _user = updated);
      if (updated.isApproved) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => MainShellScreen(initialUser: updated),
          ),
        );
      }
    });
  }

  Future<void> _refreshStatus() async {
    setState(() => _checking = true);
    try {
      final latest = await AuthService.instance.fetchMe();
      if (!mounted) return;
      setState(() => _user = latest);
      if (latest.isApproved) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => MainShellScreen(initialUser: latest),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Current account status: ${latest.status}')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to check status: $e')),
      );
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _signOut() async {
    SocketService.instance.disconnect();
    await AuthService.instance.signOut();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  void dispose() {
    _userSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isRejected = _user.isRejected;

    return Scaffold(
      backgroundColor: AppColors.pureWhite,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const InfraksyonLogo(fontSize: 24),
                  const SizedBox(height: 32),
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: isRejected
                          ? AppColors.statusRejectedBg
                          : AppColors.primaryOrange.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isRejected
                          ? Icons.cancel_outlined
                          : Icons.hourglass_top_rounded,
                      color: isRejected
                          ? AppColors.statusRejected
                          : AppColors.primaryOrange,
                      size: 42,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    isRejected ? 'Verification Declined' : 'Pending Approval',
                    style: GoogleFonts.poppins(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: AppColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isRejected
                        ? 'Your resident registration could not be verified. Please contact your barangay helpdesk or re-register with clear ID photos.'
                        : 'Hi ${_user.firstName}! Your account and submitted ID are currently under verification. Once approved, this screen will automatically unlock.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      height: 1.5,
                      color: AppColors.mutedSlate,
                    ),
                  ),
                  const SizedBox(height: 24),
                  SoftCard(
                    color: AppColors.softOffWhite,
                    child: Column(
                      children: [
                        _InfoRow(label: 'Resident', value: _user.fullName),
                        const Divider(height: 18, color: AppColors.subtleBorder),
                        _InfoRow(label: 'Email', value: _user.email),
                        const Divider(height: 18, color: AppColors.subtleBorder),
                        _InfoRow(label: 'Barangay', value: _user.barangay),
                        const Divider(height: 18, color: AppColors.subtleBorder),
                        _InfoRow(
                          label: 'Account Status',
                          value: _user.status.toUpperCase(),
                          highlight: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  PrimaryButton(
                    label: 'Check Approval Status',
                    loading: _checking,
                    icon: Icons.refresh_rounded,
                    onPressed: _refreshStatus,
                  ),
                  const SizedBox(height: 12),
                  SecondaryButton(
                    label: 'Sign Out',
                    icon: Icons.logout_rounded,
                    onPressed: _signOut,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _InfoRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(fontSize: 13, color: AppColors.mutedSlate),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: highlight ? AppColors.primaryOrange : AppColors.charcoal,
            ),
          ),
        ),
      ],
    );
  }
}
