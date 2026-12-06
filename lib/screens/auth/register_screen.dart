import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/app_theme.dart';
import '../../core/brand_widgets.dart';
import '../../core/media_location_helper.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import 'pending_approval_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _step1FormKey = GlobalKey<FormState>();
  final _step2FormKey = GlobalKey<FormState>();

  int _step = 1;
  bool _loading = false;
  bool _codeSent = false;
  String? _devPreviewCode;
  String? _errorText;

  // Step 1
  final _emailCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  // Step 2
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();
  final _fullNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _barangayCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();

  bool _obscurePass = true;
  bool _obscureConfirm = true;
  String _selectedIdType = 'Philippine National ID (PhilSys)';

  XFile? _idPhotoFile;
  String? _idPhotoUrl;
  XFile? _selfieFile;
  String? _selfieUrl;

  static const List<String> _idTypes = [
    'Philippine National ID (PhilSys)',
    "Driver's License",
    'Passport',
    'UMID / SSS ID',
    "Voter's ID / Certification",
    'Postal ID',
  ];

  @override
  void dispose() {
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    _fullNameCtrl.dispose();
    _phoneCtrl.dispose();
    _barangayCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendVerificationCode() async {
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
      final preview = await AuthService.instance.sendEmailVerification(email);
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        _devPreviewCode = preview;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('6-digit verification code sent!')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyCodeAndProceed() async {
    if (!(_step1FormKey.currentState?.validate() ?? false)) return;

    setState(() {
      _loading = true;
      _errorText = null;
    });

    try {
      await AuthService.instance.verifyEmailCode(
        email: _emailCtrl.text,
        code: _otpCtrl.text,
      );
      if (!mounted) return;
      setState(() {
        _step = 2;
        _errorText = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickAndUpload({required bool isIdPhoto}) async {
    try {
      final source = await MediaLocationHelper.choosePhotoSourceSheet(
        context,
        title: isIdPhoto ? 'Upload Government ID' : 'Take or Select Selfie',
      );
      if (source == null || !mounted) return;

      final result = await MediaLocationHelper.pickPhoto(
        context: context,
        source: source,
        preferredCamera: isIdPhoto ? CameraDevice.rear : CameraDevice.front,
      );
      if (result == null || !mounted) return;

      setState(() {
        _loading = true;
        _errorText = null;
      });

      final uploadedUrl = await ApiClient.instance.uploadImage(result.file);
      if (!mounted) return;

      setState(() {
        if (isIdPhoto) {
          _idPhotoFile = result.file;
          _idPhotoUrl = uploadedUrl;
        } else {
          _selfieFile = result.file;
          _selfieUrl = uploadedUrl;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = 'Photo upload failed: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitRegistration() async {
    if (!(_step2FormKey.currentState?.validate() ?? false)) return;

    if (_idPhotoUrl == null || _selfieUrl == null) {
      setState(() {
        _errorText = 'Please upload both your Government ID photo and a selfie.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _errorText = null;
    });

    try {
      final user = await AuthService.instance.register(
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
        fullName: _fullNameCtrl.text,
        phone: _phoneCtrl.text,
        barangay: _barangayCtrl.text,
        address: _addressCtrl.text,
        idType: _selectedIdType,
        idPhotoUrl: _idPhotoUrl,
        selfieUrl: _selfieUrl,
      );
      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => PendingApprovalScreen(initialUser: user),
        ),
        (route) => false,
      );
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
          onPressed: () {
            if (_step == 2) {
              setState(() => _step = 1);
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.primaryOrange.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      _step == 1
                          ? 'Step 1 of 2 · Email Verification'
                          : 'Step 2 of 2 · Account & Identity',
                      style: GoogleFonts.inter(
                        color: AppColors.primaryOrange,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _step == 1 ? 'Verify your email' : 'Complete your profile',
                    style: GoogleFonts.poppins(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: AppColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _step == 1
                        ? 'We will send a 6-digit verification code to confirm your email address.'
                        : 'Provide your resident details and valid ID for community verification.',
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      color: AppColors.mutedSlate,
                    ),
                  ),
                  const SizedBox(height: 20),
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
                    const SizedBox(height: 16),
                  ],
                  if (_step == 1) _buildStep1() else _buildStep2(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep1() {
    return Form(
      key: _step1FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              hintText: 'Email address',
              prefixIcon: Icon(
                Icons.mail_outline_rounded,
                color: AppColors.placeholderGray,
              ),
            ),
            validator: (v) {
              final val = (v ?? '').trim();
              if (val.isEmpty || !val.contains('@')) {
                return 'Enter a valid email address';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          SecondaryButton(
            label: _codeSent ? 'Resend 6-Digit Code' : 'Send Verification Code',
            icon: Icons.mark_email_read_outlined,
            textColor: AppColors.primaryOrange,
            onPressed: _loading ? null : _sendVerificationCode,
          ),
          if (_devPreviewCode != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.statusPendingBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.developer_mode_rounded,
                    color: AppColors.statusPending,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Local Dev OTP Preview: $_devPreviewCode',
                      style: GoogleFonts.inter(
                        color: AppColors.statusPending,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (_codeSent) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.statusResolvedBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.mark_email_read_outlined,
                    color: AppColors.statusResolved,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Verification code sent to ${_emailCtrl.text.trim()}. Check your Gmail inbox or Spam folder.',
                      style: GoogleFonts.inter(
                        color: AppColors.statusResolved,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_codeSent) ...[
            const SizedBox(height: 20),
            TextFormField(
              controller: _otpCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(
                hintText: 'Enter 6-digit OTP code',
                counterText: '',
                prefixIcon: Icon(
                  Icons.pin_outlined,
                  color: AppColors.placeholderGray,
                ),
              ),
              validator: (v) {
                if (!RegExp(r'^\d{6}$').hasMatch((v ?? '').trim())) {
                  return 'Enter the 6-digit verification code';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),
            PrimaryButton(
              label: 'Verify & Continue',
              loading: _loading,
              onPressed: _verifyCodeAndProceed,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStep2() {
    return Form(
      key: _step2FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _fullNameCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'Full Name'),
            validator: (v) => (v ?? '').trim().length < 3 ? 'Enter your full name' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(hintText: 'Mobile Number (e.g. 0917...)'),
            validator: (v) => (v ?? '').trim().length < 7 ? 'Enter a valid mobile number' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _barangayCtrl,
            decoration: const InputDecoration(hintText: 'Barangay / District'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your barangay' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _addressCtrl,
            decoration: const InputDecoration(hintText: 'Street Address'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your street address' : null,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _selectedIdType,
            decoration: const InputDecoration(hintText: 'Government ID Type'),
            items: _idTypes
                .map(
                  (id) => DropdownMenuItem(
                    value: id,
                    child: Text(id, overflow: TextOverflow.ellipsis),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _selectedIdType = v);
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _passwordCtrl,
            obscureText: _obscurePass,
            decoration: InputDecoration(
              hintText: 'Password (min 8 characters)',
              suffixIcon: IconButton(
                onPressed: () => setState(() => _obscurePass = !_obscurePass),
                icon: Icon(
                  _obscurePass ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: AppColors.placeholderGray,
                ),
              ),
            ),
            validator: (v) => (v ?? '').length < 8 ? 'Minimum 8 characters' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _confirmPasswordCtrl,
            obscureText: _obscureConfirm,
            decoration: InputDecoration(
              hintText: 'Confirm Password',
              suffixIcon: IconButton(
                onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                icon: Icon(
                  _obscureConfirm
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: AppColors.placeholderGray,
                ),
              ),
            ),
            validator: (v) =>
                v != _passwordCtrl.text ? 'Passwords do not match' : null,
          ),
          const SizedBox(height: 18),
          Text(
            'Identity Verification Photos',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              fontSize: 14.5,
              color: AppColors.charcoal,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _UploadTile(
                  title: 'Gov. ID Photo',
                  fileName: _idPhotoFile?.name,
                  uploaded: _idPhotoUrl != null,
                  icon: Icons.badge_outlined,
                  onTap: _loading ? null : () => _pickAndUpload(isIdPhoto: true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _UploadTile(
                  title: 'Selfie Photo',
                  fileName: _selfieFile?.name,
                  uploaded: _selfieUrl != null,
                  icon: Icons.face_retouching_natural_outlined,
                  onTap: _loading ? null : () => _pickAndUpload(isIdPhoto: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            label: 'Create Account',
            loading: _loading,
            onPressed: _submitRegistration,
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _UploadTile extends StatelessWidget {
  final String title;
  final String? fileName;
  final bool uploaded;
  final IconData icon;
  final VoidCallback? onTap;

  const _UploadTile({
    required this.title,
    required this.fileName,
    required this.uploaded,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      border: Border.all(
        color: uploaded ? AppColors.primaryOrange : AppColors.subtleBorder,
        width: uploaded ? 1.5 : 1,
      ),
      child: Column(
        children: [
          Icon(
            uploaded ? Icons.check_circle_rounded : icon,
            color: uploaded ? AppColors.primaryOrange : AppColors.mutedSlate,
            size: 28,
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.charcoal,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            uploaded ? (fileName ?? 'Uploaded') : 'Tap to upload',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              fontSize: 11.5,
              color: uploaded ? AppColors.primaryOrange : AppColors.mutedSlate,
            ),
          ),
        ],
      ),
    );
  }
}
