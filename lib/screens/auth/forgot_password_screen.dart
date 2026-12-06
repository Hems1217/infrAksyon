import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/app_theme.dart';
import '../../core/brand_widgets.dart';
import '../../services/auth_service.dart';

class ForgotPasswordScreen extends StatefulWidget {
  final String? initialEmail;

  const ForgotPasswordScreen({super.key, this.initialEmail});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailCtrl;
  final _codeCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();

  bool _otpRequested = false;
  bool _loading = false;
  bool _obscurePass = true;
  String? _devPreviewCode;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail ?? '');
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _codeCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendResetOtp() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _errorText = 'Please enter a valid email address.');
      return;
    }

    setState(() {
      _loading = true;
      _errorText = null;
    });

    try {
      final preview = await AuthService.instance.forgotPassword(email);
      if (!mounted) return;
      setState(() {
        _otpRequested = true;
        _devPreviewCode = preview;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password reset OTP code sent!')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resetPassword() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _loading = true;
      _errorText = null;
    });

    try {
      await AuthService.instance.resetPassword(
        email: _emailCtrl.text,
        code: _codeCtrl.text,
        newPassword: _newPassCtrl.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password updated! You can now log in.')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pureWhite,
      appBar: AppBar(
        backgroundColor: AppColors.pureWhite,
        title: const InfraksyonLogo(fontSize: 20),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      widget.initialEmail != null
                          ? 'Change Password'
                          : 'Forgot Password',
                      style: GoogleFonts.poppins(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: AppColors.charcoal,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Request a 6-digit OTP code to verify your email and set a new password.',
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        color: AppColors.mutedSlate,
                      ),
                    ),
                    const SizedBox(height: 22),
                    if (_errorText != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.statusRejectedBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _errorText!,
                          style: GoogleFonts.inter(
                            color: AppColors.statusRejected,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    TextFormField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      readOnly: widget.initialEmail != null,
                      decoration: const InputDecoration(
                        hintText: 'Email address',
                        prefixIcon: Icon(
                          Icons.mail_outline_rounded,
                          color: AppColors.placeholderGray,
                        ),
                      ),
                      validator: (v) => (v ?? '').contains('@')
                          ? null
                          : 'Enter a valid email address',
                    ),
                    const SizedBox(height: 14),
                    SecondaryButton(
                      label: _otpRequested ? 'Resend Reset OTP' : 'Send Reset OTP',
                      textColor: AppColors.primaryOrange,
                      icon: Icons.send_rounded,
                      onPressed: _loading ? null : _sendResetOtp,
                    ),
                    if (_devPreviewCode != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.statusPendingBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Local Dev Reset OTP Preview: $_devPreviewCode',
                          style: GoogleFonts.inter(
                            color: AppColors.statusPending,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ] else if (_otpRequested) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.statusResolvedBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Reset code sent to ${_emailCtrl.text.trim()}. Check your Gmail inbox or Spam folder.',
                          style: GoogleFonts.inter(
                            color: AppColors.statusResolved,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                    if (_otpRequested) ...[
                      const SizedBox(height: 18),
                      TextFormField(
                        controller: _codeCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        decoration: const InputDecoration(
                          hintText: '6-digit OTP code',
                          counterText: '',
                        ),
                        validator: (v) =>
                            RegExp(r'^\d{6}$').hasMatch((v ?? '').trim())
                                ? null
                                : 'Enter the 6-digit OTP',
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _newPassCtrl,
                        obscureText: _obscurePass,
                        decoration: InputDecoration(
                          hintText: 'New Password (min 8 characters)',
                          suffixIcon: IconButton(
                            onPressed: () =>
                                setState(() => _obscurePass = !_obscurePass),
                            icon: Icon(
                              _obscurePass
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              color: AppColors.placeholderGray,
                            ),
                          ),
                        ),
                        validator: (v) => (v ?? '').length < 8
                            ? 'Minimum 8 characters'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _confirmPassCtrl,
                        obscureText: _obscurePass,
                        decoration: const InputDecoration(
                          hintText: 'Confirm New Password',
                        ),
                        validator: (v) => v != _newPassCtrl.text
                            ? 'Passwords do not match'
                            : null,
                      ),
                      const SizedBox(height: 20),
                      PrimaryButton(
                        label: 'Reset Password',
                        loading: _loading,
                        onPressed: _resetPassword,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
