import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/app_theme.dart';
import '../../core/brand_widgets.dart';
import '../../services/auth_service.dart';
import '../admin/admin_shell_screen.dart';
import '../main_shell_screen.dart';
import 'forgot_password_screen.dart';
import 'pending_approval_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController(text: 'test@infraksyon.local');
  final _passwordCtrl = TextEditingController(text: 'Password123!');

  bool _obscurePassword = true;
  bool _loading = false;
  bool _cardHovered = false;
  String? _errorText;

  static const Color _bodyBlackBg = Color(0xFF07080B);
  static const Color _cardBlackBg = Color(0xFF0F1117);
  static const Color _inputDarkFill = Color(0xFF181B24);
  static const Color _inputDarkBorder = Color(0xFF2C3242);
  static const Color _textMutedDark = Color(0xFF94A3B8);

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitLogin() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _loading = true;
      _errorText = null;
    });

    try {
      final user = await AuthService.instance.login(
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
      );
      if (!mounted) return;

      if (user.isApproved) {
        if (user.role == 'admin') {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => AdminShellScreen(initialUser: user),
            ),
          );
        } else {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => MainShellScreen(initialUser: user),
            ),
          );
        }
      } else {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => PendingApprovalScreen(initialUser: user),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _handleSignUp() async {
    final agreed = await showTermsConsentModal(context);
    if (!agreed || !mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const RegisterScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bodyBlackBg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth >= 900;
            final isTabletLandscape =
                constraints.maxWidth >= 820 && constraints.maxHeight <= 650;

            if (isDesktop || isTabletLandscape) {
              return _buildWideLayout(constraints);
            } else if (constraints.maxWidth >= 600) {
              return _buildTabletPortraitLayout(constraints);
            } else {
              return _buildPhoneLayout(constraints);
            }
          },
        ),
      ),
    );
  }

  List<BoxShadow> _buildNeonGlowShadows(bool hovered) {
    return [
      BoxShadow(
        color: AppColors.primaryOrange.withValues(
          alpha: hovered ? 0.60 : 0.35,
        ),
        blurRadius: hovered ? 44 : 28,
        spreadRadius: hovered ? 4 : 1.5,
        offset: const Offset(0, 4),
      ),
      BoxShadow(
        color: AppColors.heroOrangeStart.withValues(
          alpha: hovered ? 0.40 : 0.20,
        ),
        blurRadius: hovered ? 95 : 65,
        spreadRadius: hovered ? 10 : 3,
      ),
      BoxShadow(
        color: const Color(0xFFF04A14).withValues(
          alpha: hovered ? 0.25 : 0.10,
        ),
        blurRadius: hovered ? 140 : 90,
        spreadRadius: hovered ? 18 : 6,
      ),
    ];
  }

  /// Desktop & Laptop Layout (Split 2-column view with neon orange hover effect on black body)
  Widget _buildWideLayout(BoxConstraints constraints) {
    final cardHeight = (constraints.maxHeight * 0.88).clamp(540.0, 720.0);
    final cardWidth = math.min(
      1100.0,
      math.max(320.0, constraints.maxWidth - 56),
    );

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
        child: MouseRegion(
          onEnter: (_) => setState(() => _cardHovered = true),
          onExit: (_) => setState(() => _cardHovered = false),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            width: cardWidth,
            height: cardHeight,
            decoration: BoxDecoration(
              color: _cardBlackBg,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: _cardHovered
                    ? AppColors.primaryOrange
                    : AppColors.primaryOrange.withValues(alpha: 0.45),
                width: _cardHovered ? 2.0 : 1.3,
              ),
              boxShadow: _buildNeonGlowShadows(_cardHovered),
            ),
            child: Row(
              children: [
                // Left: Hero Picture with Construction / Hard Hat & Skyline
                Expanded(
                  flex: 5,
                  child: ClipRRect(
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(26),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          'assets/images/login_hero.jpg',
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _fallbackHeroPattern(),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.05),
                                Colors.black.withValues(alpha: 0.55),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 28,
                          bottom: 28,
                          right: 28,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryOrange,
                                  borderRadius: BorderRadius.circular(20),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.primaryOrange.withValues(
                                        alpha: 0.5,
                                      ),
                                      blurRadius: 12,
                                    ),
                                  ],
                                ),
                                child: Text(
                                  'Citizen Infrastructure Portal',
                                  style: GoogleFonts.inter(
                                    color: AppColors.pureWhite,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Empowering residents to report, track, and resolve local public works.',
                                style: GoogleFonts.poppins(
                                  color: AppColors.pureWhite,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Right: Login Form on sleek Black Background
                Expanded(
                  flex: 5,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 48,
                        vertical: 32,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: _buildFormCardContent(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Tablet Portrait Layout (Black Card Box with Neon Glow on Black Body)
  Widget _buildTabletPortraitLayout(BoxConstraints constraints) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: MouseRegion(
          onEnter: (_) => setState(() => _cardHovered = true),
          onExit: (_) => setState(() => _cardHovered = false),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: _cardBlackBg,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: _cardHovered
                      ? AppColors.primaryOrange
                      : AppColors.primaryOrange.withValues(alpha: 0.45),
                  width: _cardHovered ? 2.0 : 1.3,
                ),
                boxShadow: _buildNeonGlowShadows(_cardHovered),
              ),
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(22),
                    ),
                    child: SizedBox(
                      height: 220,
                      width: double.infinity,
                      child: Image.asset(
                        'assets/images/login_hero.jpg',
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _fallbackHeroPattern(),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(36, 28, 36, 32),
                    child: _buildFormCardContent(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Mobile Phone Layout (Neon Glow on Black Body)
  Widget _buildPhoneLayout(BoxConstraints constraints) {
    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      child: Column(
        children: [
          // Top Hero image with curved bottom
          Stack(
            children: [
              SizedBox(
                height: 190,
                width: double.infinity,
                child: Image.asset(
                  'assets/images/login_hero.jpg',
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _fallbackHeroPattern(),
                ),
              ),
              Container(
                height: 190,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.50),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: 14,
                left: 18,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: _cardBlackBg.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.primaryOrange.withValues(alpha: 0.5),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primaryOrange.withValues(alpha: 0.35),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: const AppLogoImage(size: 40),
                ),
              ),
            ],
          ),
          // Black Form Card with Neon Orange Shadow on Black Body
          Transform.translate(
            offset: const Offset(0, -18),
            child: MouseRegion(
              onEnter: (_) => setState(() => _cardHovered = true),
              onExit: (_) => setState(() => _cardHovered = false),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 28),
                decoration: BoxDecoration(
                  color: _cardBlackBg,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: _cardHovered
                        ? AppColors.primaryOrange
                        : AppColors.primaryOrange.withValues(alpha: 0.45),
                    width: _cardHovered ? 1.8 : 1.2,
                  ),
                  boxShadow: _buildNeonGlowShadows(_cardHovered),
                ),
                child: _buildFormCardContent(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Reusable form body styled for the black background
  Widget _buildFormCardContent() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Official InfrAksyon Emblem Logo & Header
          Align(
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppLogoImage(
                  size: 56,
                  borderRadius: BorderRadius.all(Radius.circular(14)),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const InfraksyonLogo(
                        fontSize: 17,
                        onOrangeBackground: true,
                      ),
                      Text(
                        'Citizen Reporting Portal',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: _textMutedDark,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Bold Login title in pure white
          Text(
            'Login',
            style: GoogleFonts.poppins(
              fontSize: 32,
              fontWeight: FontWeight.w700,
              color: AppColors.pureWhite,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 20),

          // Error notification banner if any
          if (_errorText != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.statusRejected.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.statusRejected.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: Color(0xFFF87171),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _errorText!,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: const Color(0xFFFCA5A5),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Email label & quick account switch (Citizen / Admin)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Email',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFE2E8F0),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _emailCtrl.text = 'test@infraksyon.local';
                        _passwordCtrl.text = 'Password123!';
                      });
                    },
                    child: Text(
                      'Citizen',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _emailCtrl.text == 'test@infraksyon.local'
                            ? AppColors.primaryOrange
                            : _textMutedDark,
                      ),
                    ),
                  ),
                  Text(
                    '  |  ',
                    style: GoogleFonts.inter(
                      fontSize: 11.5,
                      color: _textMutedDark,
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _emailCtrl.text = 'admin@infraksyon.local';
                        _passwordCtrl.text = 'Admin123!';
                      });
                    },
                    child: Text(
                      'Admin',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _emailCtrl.text == 'admin@infraksyon.local'
                            ? AppColors.primaryOrange
                            : _textMutedDark,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            style: GoogleFonts.inter(fontSize: 14, color: AppColors.pureWhite),
            decoration: InputDecoration(
              hintText: 'username@gmail.com',
              hintStyle: GoogleFonts.inter(
                color: const Color(0xFF64748B),
                fontSize: 13.5,
              ),
              filled: true,
              fillColor: _inputDarkFill,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _inputDarkBorder, width: 1.2),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: AppColors.primaryOrange,
                  width: 1.5,
                ),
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
          const SizedBox(height: 16),

          // Password label & input
          Text(
            'Password',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: const Color(0xFFE2E8F0),
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _passwordCtrl,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submitLogin(),
            style: GoogleFonts.inter(fontSize: 14, color: AppColors.pureWhite),
            decoration: InputDecoration(
              hintText: 'Password',
              hintStyle: GoogleFonts.inter(
                color: const Color(0xFF64748B),
                fontSize: 13.5,
              ),
              filled: true,
              fillColor: _inputDarkFill,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: _inputDarkBorder, width: 1.2),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: AppColors.primaryOrange,
                  width: 1.5,
                ),
              ),
              suffixIcon: IconButton(
                onPressed: () {
                  setState(() => _obscurePassword = !_obscurePassword);
                },
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: _textMutedDark,
                  size: 20,
                ),
              ),
            ),
            validator: (v) {
              if ((v ?? '').isEmpty) return 'Enter your password';
              return null;
            },
          ),
          const SizedBox(height: 10),

          // Forgot Password? aligned right
          Align(
            alignment: Alignment.centerRight,
            child: GestureDetector(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const ForgotPasswordScreen(),
                  ),
                );
              },
              child: Text(
                'Forgot Password?',
                style: GoogleFonts.inter(
                  color: AppColors.primaryOrange,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),

          // Primary Solid Orange "Sign in" Button with Neon Glow
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _loading ? null : _submitLogin,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryOrange,
                foregroundColor: AppColors.pureWhite,
                elevation: 4,
                shadowColor: AppColors.primaryOrange.withValues(alpha: 0.6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: _loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: AppColors.pureWhite,
                      ),
                    )
                  : const Text('Sign in'),
            ),
          ),
          const SizedBox(height: 24),

          // Bottom Register link on Dark
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                "Don't have an account yet? ",
                style: GoogleFonts.inter(
                  color: _textMutedDark,
                  fontSize: 13,
                ),
              ),
              GestureDetector(
                onTap: _handleSignUp,
                child: Text(
                  'Register for free',
                  style: GoogleFonts.inter(
                    color: AppColors.primaryOrange,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _fallbackHeroPattern() {
    return Container(
      color: const Color(0xFF1E293B),
      child: Center(
        child: Icon(
          Icons.architecture_rounded,
          size: 64,
          color: AppColors.primaryOrange.withValues(alpha: 0.6),
        ),
      ),
    );
  }
}
