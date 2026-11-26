import 'dart:async';
import 'package:auto_route/auto_route.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:gap/gap.dart';

import 'package:medusa_admin/src/core/constants/colors.dart';
import 'package:medusa_admin/src/core/constants/strings.dart';
import 'package:medusa_admin/src/core/extensions/context_extension.dart';
import 'package:medusa_admin/src/core/extensions/snack_bar_extension.dart';
import 'package:medusa_admin/src/core/extensions/string_extension.dart';
import 'package:medusa_admin/src/core/extensions/text_style_extension.dart';
import 'package:medusa_admin/src/core/utils/hide_keyboard.dart';
import 'package:medusa_admin/src/features/auth/data/service/auth_preference_service.dart';
import 'package:medusa_admin/src/features/auth/presentation/widgets/email_text_field.dart';
import 'components/sign_in_medusa_logo.dart';

@RoutePage()
class ResetPasswordView extends StatefulWidget {
  const ResetPasswordView({super.key});

  @override
  State<ResetPasswordView> createState() => _ResetPasswordViewState();
}

class _ResetPasswordViewState extends State<ResetPasswordView> {
  final emailCtrl = TextEditingController();
  final otpCtrl = TextEditingController();
  final passwordCtrl = TextEditingController();
  final confirmPasswordCtrl = TextEditingController();
  final formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  bool _otpSent = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  int _resendCooldown = 0;
  Timer? _cooldownTimer;

  Dio _createDio() {
    final base = AuthPreferenceService.baseUrlGetter?.isNotEmpty == true
        ? AuthPreferenceService.baseUrlGetter!
        : AppConstants.baseUrl;
    return Dio(BaseOptions(
      baseUrl: base,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      headers: {'Content-Type': 'application/json'},
    ));
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _resendCooldown = 45);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendCooldown <= 1) {
        timer.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown--);
      }
    });
  }

  Future<void> _requestOtp() async {
    final email = emailCtrl.text.trim();
    if (email.isEmpty || !email.isEmail) {
      context.showSignInErrorSnackBar('Please enter a valid email address');
      return;
    }

    context.unfocus();
    setState(() => _isLoading = true);
    try {
      final res = await _createDio().post(
        '/admin/users/password-reset-otp/request',
        data: {'email': email},
      );
      if (!mounted) return;
      final data = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{};
      final msg = data['message']?.toString() ??
          'A 6-digit password reset code has been sent to $email.';
      setState(() {
        _otpSent = true;
        _isLoading = false;
      });
      _startCooldown();
      context.showSnackBar(msg);
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      final serverMsg = e.response?.data is Map
          ? (e.response?.data['message']?.toString() ?? e.message)
          : e.message;
      context.showSignInErrorSnackBar(serverMsg ?? 'Failed to request reset code');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      context.showSignInErrorSnackBar('Error requesting reset code: $e');
    }
  }

  Future<void> _confirmOtpAndReset() async {
    if (formKey.currentState?.validate() == false) return;

    final email = emailCtrl.text.trim();
    final code = otpCtrl.text.trim();
    final password = passwordCtrl.text;

    if (code.length != 6) {
      context.showSignInErrorSnackBar('Please enter the 6-digit verification code');
      return;
    }
    if (password.length < 8) {
      context.showSignInErrorSnackBar('Password must be at least 8 characters long');
      return;
    }
    if (password != confirmPasswordCtrl.text) {
      context.showSignInErrorSnackBar('Passwords do not match');
      return;
    }

    context.unfocus();
    setState(() => _isLoading = true);
    try {
      final res = await _createDio().post(
        '/admin/users/password-reset-otp/confirm',
        data: {
          'email': email,
          'code': code,
          'password': password,
        },
      );
      if (!mounted) return;
      setState(() => _isLoading = false);
      final data = res.data is Map ? Map<String, dynamic>.from(res.data as Map) : <String, dynamic>{};
      final msg = data['message']?.toString() ??
          'Password updated successfully. You can now sign in.';
      context.showSnackBar(msg);
      context.maybePop();
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      final serverMsg = e.response?.data is Map
          ? (e.response?.data['message']?.toString() ?? e.message)
          : e.message;
      context.showSignInErrorSnackBar(serverMsg ?? 'Invalid or expired reset code');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      context.showSignInErrorSnackBar('Error resetting password: $e');
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    emailCtrl.dispose();
    otpCtrl.dispose();
    passwordCtrl.dispose();
    confirmPasswordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const manatee = ColorManager.manatee;
    final tr = context.tr;
    return HideKeyboard(
      child: Scaffold(
        appBar: AppBar(
          systemOverlayStyle: context.defaultSystemUiOverlayStyle,
          leading: const CloseButton(),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        extendBodyBehindAppBar: true,
        body: Stack(
          children: [
            Positioned.fill(
              child: Opacity(
                opacity: context.isDark ? 0.03 : 0.05,
                child: Image.asset(
                  'assets/images/splash_login_background.png',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Hero(
                        tag: 'medusa',
                        child: SignInMedusaLogo(rotate: _isLoading),
                      ),
                      const Gap(16.0),
                      Text(
                        'Afriomarkets',
                        style: context.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF344F16),
                        ),
                      ),
                      Text(
                        _otpSent ? 'Verify OTP & New Password' : 'Password Recovery',
                        style: context.bodyLarge?.copyWith(
                          color: const Color(0xFFE48629),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Gap(24.0),
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16.0),
                        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 24.0),
                        decoration: BoxDecoration(
                          color: context.theme.cardColor,
                          borderRadius: const BorderRadius.all(Radius.circular(16.0)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 16,
                              offset: const Offset(0, 8),
                            ),
                          ],
                          border: Border.all(
                            color: context.theme.dividerColor.withValues(alpha: 0.6),
                            width: 1,
                          ),
                        ),
                        child: Form(
                          key: formKey,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _otpSent
                                    ? 'Enter 6-Digit Verification Code'
                                    : tr.resetTokenCardResetYourPassword,
                                style: context.bodyLargeW600?.copyWith(
                                  color: const Color(0xFF344F16),
                                ),
                              ),
                              const Gap(8.0),
                              Text(
                                _otpSent
                                    ? 'Enter the 6-digit OTP sent to ${emailCtrl.text.trim()} and choose a new password (at least 8 characters).'
                                    : 'Enter your account email address and we will send a 6-digit OTP code to reset your password.',
                                style: context.bodyMedium?.copyWith(color: manatee),
                                textAlign: TextAlign.center,
                              ),
                              const Gap(20.0),
                              Hero(
                                tag: 'email',
                                child: EmailTextField(
                                  controller: emailCtrl,
                                  enabled: !_isLoading && !_otpSent,
                                  textInputAction: _otpSent ? TextInputAction.next : TextInputAction.done,
                                  onSubmitted: (_) {
                                    if (!_otpSent) _requestOtp();
                                  },
                                  validator: (val) {
                                    if (val?.isEmpty == true) {
                                      return 'Field is required';
                                    }
                                    if (!emailCtrl.text.trim().isEmail) {
                                      return 'Invalid email';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              if (_otpSent) ...[
                                const Gap(16.0),
                                TextFormField(
                                  controller: otpCtrl,
                                  enabled: !_isLoading,
                                  keyboardType: TextInputType.number,
                                  maxLength: 6,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 22,
                                    letterSpacing: 8,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  decoration: InputDecoration(
                                    labelText: '6-Digit OTP Code',
                                    hintText: '000000',
                                    counterText: '',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  validator: (val) {
                                    if (val == null || val.trim().length != 6) {
                                      return 'Enter the 6-digit code';
                                    }
                                    return null;
                                  },
                                ),
                                const Gap(14.0),
                                TextFormField(
                                  controller: passwordCtrl,
                                  enabled: !_isLoading,
                                  obscureText: _obscurePassword,
                                  decoration: InputDecoration(
                                    labelText: 'New Password',
                                    hintText: 'At least 8 characters',
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    suffixIcon: IconButton(
                                      icon: Icon(_obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined),
                                      onPressed: () => setState(
                                          () => _obscurePassword = !_obscurePassword),
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  validator: (val) {
                                    if (val == null || val.isEmpty) {
                                      return 'New password is required';
                                    }
                                    if (val.length < 8) {
                                      return 'Password must be at least 8 characters';
                                    }
                                    return null;
                                  },
                                ),
                                const Gap(14.0),
                                TextFormField(
                                  controller: confirmPasswordCtrl,
                                  enabled: !_isLoading,
                                  obscureText: _obscureConfirm,
                                  decoration: InputDecoration(
                                    labelText: 'Confirm New Password',
                                    prefixIcon: const Icon(Icons.lock_reset_outlined),
                                    suffixIcon: IconButton(
                                      icon: Icon(_obscureConfirm
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined),
                                      onPressed: () => setState(
                                          () => _obscureConfirm = !_obscureConfirm),
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  validator: (val) {
                                    if (val != passwordCtrl.text) {
                                      return 'Passwords do not match';
                                    }
                                    return null;
                                  },
                                ),
                                const Gap(10.0),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    TextButton(
                                      onPressed: _isLoading
                                          ? null
                                          : () => setState(() {
                                                _otpSent = false;
                                                otpCtrl.clear();
                                              }),
                                      child: const Text('Change Email'),
                                    ),
                                    TextButton(
                                      onPressed: (_isLoading || _resendCooldown > 0)
                                          ? null
                                          : _requestOtp,
                                      child: Text(
                                        _resendCooldown > 0
                                            ? 'Resend in ${_resendCooldown}s'
                                            : 'Resend OTP',
                                        style: const TextStyle(color: Color(0xFFE48629)),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              const Gap(20.0),
                              Hero(
                                tag: 'continue',
                                child: FilledButton(
                                  onPressed: _isLoading
                                      ? null
                                      : (_otpSent ? _confirmOtpAndReset : _requestOtp),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF344F16),
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(double.infinity, 50.0),
                                    shape: const RoundedRectangleBorder(
                                      borderRadius: BorderRadius.all(Radius.circular(10.0)),
                                    ),
                                  ),
                                  child: _isLoading
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Text(
                                          _otpSent ? 'Confirm & Update Password' : 'Send Reset OTP',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
