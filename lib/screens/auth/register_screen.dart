import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  final _formKey = GlobalKey<FormState>();

  bool _sendingOtp = false;
  bool _verifyingOtp = false;
  bool _submitting = false;
  bool _uploadingPhoto = false;
  bool _codeSent = false;
  bool _emailVerified = false;
  String? _devPreviewCode;
  String? _errorText;

  // Basic Fill-Up Form
  final _fullNameCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _barangayCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();

  // Email & OTP
  final _emailCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  // Password & Re-type Password
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  bool _obscurePass = true;
  bool _obscureConfirm = true;
  String _selectedIdType = 'Philippine National ID (PhilSys)';

  XFile? _idPhotoFile;
  Uint8List? _idPhotoBytes;
  String? _idPhotoUrl;

  XFile? _selfieFile;
  Uint8List? _selfieBytes;
  String? _selfieUrl;

  static const List<String> _idTypes = [
    'Philippine National ID (PhilSys)',
    "Driver's License",
    'Passport',
    'UMID / SSS ID',
    "Voter's ID / Certification",
    'Postal ID',
  ];

  bool get _isBusy => _sendingOtp || _verifyingOtp || _submitting || _uploadingPhoto;

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _ageCtrl.dispose();
    _phoneCtrl.dispose();
    _barangayCtrl.dispose();
    _addressCtrl.dispose();
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendVerificationCode() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      setState(() => _errorText = 'Please enter a valid email address (e.g. name@gmail.com).');
      return;
    }

    setState(() {
      _sendingOtp = true;
      _errorText = null;
      _emailVerified = false;
    });

    try {
      final preview = await AuthService.instance.sendEmailVerification(email);
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        _devPreviewCode = preview;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            preview != null
                ? 'Verification OTP ready (Dev code: $preview)'
                : '6-digit verification code sent to $email!',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = e.toString());
    } finally {
      if (mounted) setState(() => _sendingOtp = false);
    }
  }

  Future<void> _verifyOtpCode() async {
    final email = _emailCtrl.text.trim();
    final code = _otpCtrl.text.trim();
    if (!email.contains('@')) {
      setState(() => _errorText = 'Please enter your email address first.');
      return;
    }
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _errorText = 'Enter the 6-digit verification code.');
      return;
    }

    setState(() {
      _verifyingOtp = true;
      _errorText = null;
    });

    try {
      await AuthService.instance.verifyEmailCode(email: email, code: code);
      if (!mounted) return;
      setState(() => _emailVerified = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Email verified successfully!')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = e.toString());
    } finally {
      if (mounted) setState(() => _verifyingOtp = false);
    }
  }

  Future<void> _captureOrPickPhoto({
    required bool isIdPhoto,
    ImageSource source = ImageSource.camera,
  }) async {
    try {
      final result = await MediaLocationHelper.pickPhoto(
        context: context,
        source: source,
        preferredCamera: isIdPhoto ? CameraDevice.rear : CameraDevice.front,
        cameraTitle: isIdPhoto ? 'Capture Government ID Photo' : 'Take Verification Selfie',
      );
      if (result == null || !mounted) return;

      setState(() {
        _uploadingPhoto = true;
        _errorText = null;
      });

      final uploadedUrl = await ApiClient.instance.uploadImage(result.file);
      if (!mounted) return;

      setState(() {
        if (isIdPhoto) {
          _idPhotoFile = result.file;
          _idPhotoBytes = result.bytes;
          _idPhotoUrl = uploadedUrl;
        } else {
          _selfieFile = result.file;
          _selfieBytes = result.bytes;
          _selfieUrl = uploadedUrl;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = 'Photo upload failed: $e');
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _submitRegistration() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (!_emailVerified && !RegExp(r'^\d{6}$').hasMatch(_otpCtrl.text.trim())) {
      setState(() {
        _errorText = 'Please request and enter the 6-digit OTP sent to your email.';
      });
      return;
    }

    if (_idPhotoUrl == null || _selfieUrl == null) {
      setState(() {
        _errorText = 'Please capture both your Government ID picture and a Selfie using the camera.';
      });
      return;
    }

    final age = int.tryParse(_ageCtrl.text.trim());
    if (age == null || age < 15 || age > 120) {
      setState(() => _errorText = 'Please enter a valid age (15 to 120).');
      return;
    }

    setState(() {
      _submitting = true;
      _errorText = null;
    });

    try {
      final user = await AuthService.instance.register(
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
        fullName: _fullNameCtrl.text,
        phone: _phoneCtrl.text,
        age: age,
        barangay: _barangayCtrl.text,
        address: _addressCtrl.text,
        idType: _selectedIdType,
        idPhotoUrl: _idPhotoUrl,
        selfieUrl: _selfieUrl,
        otpCode: _otpCtrl.text,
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
      if (mounted) setState(() => _submitting = false);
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
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.primaryOrange.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Resident Registration · Admin Approval Required',
                        style: GoogleFonts.inter(
                          color: AppColors.primaryOrange,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Create Resident Account',
                      style: GoogleFonts.poppins(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: AppColors.charcoal,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Complete your details, verify your Gmail OTP, and capture your Government ID & Selfie.',
                      style: GoogleFonts.inter(
                        fontSize: 13.5,
                        color: AppColors.mutedSlate,
                      ),
                    ),
                    const SizedBox(height: 18),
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

                    const _SectionHeader(
                      number: '1',
                      title: 'Basic Information',
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _fullNameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        hintText: 'Full Name (e.g. Juan Dela Cruz)',
                        prefixIcon: Icon(
                          Icons.person_outline_rounded,
                          color: AppColors.placeholderGray,
                        ),
                      ),
                      validator: (v) =>
                          (v ?? '').trim().length < 3 ? 'Enter your full name' : null,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 120,
                          child: TextFormField(
                            controller: _ageCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(3),
                            ],
                            decoration: const InputDecoration(
                              hintText: 'Age',
                              prefixIcon: Icon(
                                Icons.cake_outlined,
                                color: AppColors.placeholderGray,
                              ),
                            ),
                            validator: (v) {
                              final parsed = int.tryParse((v ?? '').trim());
                              if (parsed == null || parsed < 15 || parsed > 120) {
                                return 'Age 15-120';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              hintText: 'Mobile No. (0917...)',
                              prefixIcon: Icon(
                                Icons.phone_outlined,
                                color: AppColors.placeholderGray,
                              ),
                            ),
                            validator: (v) => (v ?? '').trim().length < 7
                                ? 'Enter valid mobile no.'
                                : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _barangayCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Barangay / District',
                        prefixIcon: Icon(
                          Icons.location_city_outlined,
                          color: AppColors.placeholderGray,
                        ),
                      ),
                      validator: (v) =>
                          (v ?? '').trim().isEmpty ? 'Enter your barangay' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _addressCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Complete Address (House No., Street, Purok)',
                        prefixIcon: Icon(
                          Icons.home_outlined,
                          color: AppColors.placeholderGray,
                        ),
                      ),
                      validator: (v) =>
                          (v ?? '').trim().isEmpty ? 'Enter your address' : null,
                    ),

                    const SizedBox(height: 22),
                    const _SectionHeader(
                      number: '2',
                      title: 'Gmail / Email OTP Verification',
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      onChanged: (_) {
                        if (_emailVerified || _codeSent) {
                          setState(() {
                            _emailVerified = false;
                            _codeSent = false;
                            _devPreviewCode = null;
                          });
                        }
                      },
                      decoration: InputDecoration(
                        hintText: 'Gmail / Email address',
                        prefixIcon: const Icon(
                          Icons.mail_outline_rounded,
                          color: AppColors.placeholderGray,
                        ),
                        suffixIcon: _emailVerified
                            ? const Icon(
                                Icons.verified_rounded,
                                color: AppColors.statusResolved,
                              )
                            : null,
                      ),
                      validator: (v) {
                        final val = (v ?? '').trim();
                        if (val.isEmpty || !val.contains('@') || !val.contains('.')) {
                          return 'Enter a valid email address';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 10),
                    SecondaryButton(
                      label: _sendingOtp
                          ? 'Sending OTP...'
                          : (_codeSent ? 'Resend 6-Digit OTP' : 'Send Verification Code'),
                      icon: Icons.mark_email_read_outlined,
                      textColor: AppColors.primaryOrange,
                      onPressed: _isBusy ? null : _sendVerificationCode,
                    ),
                    if (_devPreviewCode != null) ...[
                      const SizedBox(height: 10),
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
                      const SizedBox(height: 10),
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
                                _emailVerified
                                    ? 'Email verified! You can finish your form below.'
                                    : 'Verification code sent to ${_emailCtrl.text.trim()}. Check your Gmail inbox or Spam folder.',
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
                    if (_codeSent || _emailVerified) ...[
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _otpCtrl,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: const InputDecoration(
                                hintText: '6-digit OTP',
                                counterText: '',
                                prefixIcon: Icon(
                                  Icons.pin_outlined,
                                  color: AppColors.placeholderGray,
                                ),
                              ),
                              validator: (v) {
                                if (_emailVerified) return null;
                                if (!RegExp(r'^\d{6}$').hasMatch((v ?? '').trim())) {
                                  return 'Enter 6-digit OTP';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            height: 52,
                            child: FilledButton(
                              onPressed: (_isBusy || _emailVerified) ? null : _verifyOtpCode,
                              style: FilledButton.styleFrom(
                                backgroundColor: _emailVerified
                                    ? AppColors.statusResolved
                                    : AppColors.navyDark,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                              ),
                              child: _verifyingOtp
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      _emailVerified ? 'Verified ✓' : 'Verify OTP',
                                      style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 22),
                    const _SectionHeader(
                      number: '3',
                      title: 'Account Password',
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _passwordCtrl,
                      obscureText: _obscurePass,
                      decoration: InputDecoration(
                        hintText: 'Password (min 8 characters)',
                        prefixIcon: const Icon(
                          Icons.lock_outline_rounded,
                          color: AppColors.placeholderGray,
                        ),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _obscurePass = !_obscurePass),
                          icon: Icon(
                            _obscurePass
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            color: AppColors.placeholderGray,
                          ),
                        ),
                      ),
                      validator: (v) =>
                          (v ?? '').length < 8 ? 'Minimum 8 characters' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _confirmPasswordCtrl,
                      obscureText: _obscureConfirm,
                      decoration: InputDecoration(
                        hintText: 'Re-type Password',
                        prefixIcon: const Icon(
                          Icons.lock_reset_rounded,
                          color: AppColors.placeholderGray,
                        ),
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setState(() => _obscureConfirm = !_obscureConfirm),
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

                    const SizedBox(height: 22),
                    const _SectionHeader(
                      number: '4',
                      title: 'In-App Camera · ID Picture & Selfie',
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedIdType,
                      isExpanded: true,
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
                    Row(
                      children: [
                        Expanded(
                          child: _CameraCaptureCard(
                            title: 'Gov. ID Picture',
                            fileName: _idPhotoFile?.name,
                            previewBytes: _idPhotoBytes,
                            uploaded: _idPhotoUrl != null,
                            busy: _uploadingPhoto,
                            icon: Icons.badge_outlined,
                            onCameraTap: _isBusy
                                ? null
                                : () => _captureOrPickPhoto(
                                      isIdPhoto: true,
                                      source: ImageSource.camera,
                                    ),
                            onGalleryTap: _isBusy
                                ? null
                                : () => _captureOrPickPhoto(
                                      isIdPhoto: true,
                                      source: ImageSource.gallery,
                                    ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _CameraCaptureCard(
                            title: 'Selfie Photo',
                            fileName: _selfieFile?.name,
                            previewBytes: _selfieBytes,
                            uploaded: _selfieUrl != null,
                            busy: _uploadingPhoto,
                            icon: Icons.face_retouching_natural_outlined,
                            onCameraTap: _isBusy
                                ? null
                                : () => _captureOrPickPhoto(
                                      isIdPhoto: false,
                                      source: ImageSource.camera,
                                    ),
                            onGalleryTap: _isBusy
                                ? null
                                : () => _captureOrPickPhoto(
                                      isIdPhoto: false,
                                      source: ImageSource.gallery,
                                    ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),
                    PrimaryButton(
                      label: 'Create Account',
                      loading: _submitting,
                      onPressed: _isBusy ? null : _submitRegistration,
                    ),
                    const SizedBox(height: 20),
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

class _SectionHeader extends StatelessWidget {
  final String number;
  final String title;

  const _SectionHeader({required this.number, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.primaryOrange,
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              fontSize: 14.5,
              color: AppColors.charcoal,
            ),
          ),
        ),
      ],
    );
  }
}

class _CameraCaptureCard extends StatelessWidget {
  final String title;
  final String? fileName;
  final Uint8List? previewBytes;
  final bool uploaded;
  final bool busy;
  final IconData icon;
  final VoidCallback? onCameraTap;
  final VoidCallback? onGalleryTap;

  const _CameraCaptureCard({
    required this.title,
    required this.fileName,
    required this.previewBytes,
    required this.uploaded,
    required this.busy,
    required this.icon,
    required this.onCameraTap,
    required this.onGalleryTap,
  });

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(12),
      border: Border.all(
        color: uploaded ? AppColors.primaryOrange : AppColors.subtleBorder,
        width: uploaded ? 1.5 : 1,
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onCameraTap,
            borderRadius: BorderRadius.circular(12),
            child: previewBytes != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Stack(
                      alignment: Alignment.topRight,
                      children: [
                        AspectRatio(
                          aspectRatio: 4 / 3,
                          child: Image.memory(
                            previewBytes!,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Container(
                          margin: const EdgeInsets.all(6),
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: AppColors.statusResolved,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
                      ],
                    ),
                  )
                : Container(
                    height: 92,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: AppColors.softOffWhite,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          uploaded ? Icons.check_circle_rounded : icon,
                          color: uploaded ? AppColors.primaryOrange : AppColors.mutedSlate,
                          size: 28,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          busy ? 'Uploading...' : 'Open Camera',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryOrange,
                          ),
                        ),
                      ],
                    ),
                  ),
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
          if (uploaded && fileName != null) ...[
            const SizedBox(height: 2),
            Text(
              fileName!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                fontSize: 11,
                color: AppColors.primaryOrange,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              InkWell(
                onTap: onCameraTap,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  child: Text(
                    uploaded ? 'Retake' : 'Camera',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryOrange,
                    ),
                  ),
                ),
              ),
              Text(
                '·',
                style: GoogleFonts.inter(color: AppColors.mutedSlate, fontSize: 11.5),
              ),
              InkWell(
                onTap: onGalleryTap,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  child: Text(
                    'Upload File',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.navyMid,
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
}
