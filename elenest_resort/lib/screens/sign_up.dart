import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/utils/auth_errors.dart';
import '../models/user_role.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/iprogsms_service.dart';
import '../utils/constants.dart';
import '../widgets/auth/auth_layout.dart';

/// Customer registration with iProg SMS OTP verification.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _otpController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _isLoading = false;
  bool _otpSent = false;
  int _resendSeconds = 0;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp({bool isResend = false}) async {
    final phone = _phoneController.text.trim();
    if (!IprogSmsService.isValidPhone(phone)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid Philippine mobile number (09XXXXXXXXX).'),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      await IprogSmsService.instance.sendOtp(phone);
      if (!mounted) return;
      setState(() {
        _otpSent = true;
        _resendSeconds = 60;
      });
      _startResendTimer();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isResend
                ? 'New verification code sent.'
                : 'Verification code sent to ${IprogSmsService.normalizePhone(phone)}.',
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceAll('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _startResendTimer() {
    Future<void>.delayed(const Duration(seconds: 1), () {
      if (!mounted || _resendSeconds <= 0) return;
      setState(() => _resendSeconds -= 1);
      _startResendTimer();
    });
  }

  Future<void> _handleSignUp() async {
    if (!_formKey.currentState!.validate()) return;

    if (!_otpSent) {
      await _sendOtp();
      return;
    }

    final otp = _otpController.text.trim();
    if (otp.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter the verification code from your SMS.')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final phone = IprogSmsService.normalizePhone(_phoneController.text.trim());
      await IprogSmsService.instance.verifyOtp(
        phoneNumber: phone,
        otp: otp,
      );
      await AuthService.instance.register(
        fullName: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        phone: phone,
      );
      await ApiService.instance.logout();
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoleRoutes.customerLogin,
        (route) => false,
        arguments: {
          'email': _emailController.text.trim(),
          'registered': true,
        },
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(formatAuthError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      heading: 'Create account',
      subheading: _otpSent
          ? 'Enter the SMS code sent to ${IprogSmsService.normalizePhone(_phoneController.text.trim())}'
          : 'Verify your phone number to join Elenest Resort',
      showBack: true,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_otpSent) ...[
              AuthTextField(
                label: 'FULL NAME',
                controller: _nameController,
                prefixIcon: Icons.person_outline,
                validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              AuthTextField(
                label: 'MOBILE NUMBER',
                controller: _phoneController,
                prefixIcon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                hintText: '09XXXXXXXXX',
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Required';
                  if (!IprogSmsService.isValidPhone(v.trim())) {
                    return 'Valid PH mobile required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              AuthTextField(
                label: 'EMAIL ADDRESS',
                controller: _emailController,
                prefixIcon: Icons.mail_outline,
                keyboardType: TextInputType.emailAddress,
                validator: (v) => v == null || !v.contains('@') ? 'Valid email required' : null,
              ),
              const SizedBox(height: 12),
              AuthTextField(
                label: 'PASSWORD',
                controller: _passwordController,
                obscureText: _obscurePassword,
                prefixIcon: Icons.lock_outline,
                suffixIcon: IconButton(
                  icon: Icon(_obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                ),
                validator: (v) => v == null || v.length < 6 ? 'Min 6 characters' : null,
              ),
              const SizedBox(height: 12),
              AuthTextField(
                label: 'CONFIRM PASSWORD',
                controller: _confirmController,
                obscureText: _obscureConfirm,
                prefixIcon: Icons.lock_outline,
                validator: (v) => v != _passwordController.text ? 'Passwords do not match' : null,
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.pink.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.pink.withValues(alpha: 0.25)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.phone_android_outlined, color: AppColors.pink),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Verification code sent',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Colors.grey.shade900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            IprogSmsService.normalizePhone(_phoneController.text.trim()),
                            style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _isLoading
                          ? null
                          : () => setState(() {
                                _otpSent = false;
                                _otpController.clear();
                              }),
                      child: const Text('Change number'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AuthTextField(
                label: 'VERIFICATION CODE',
                controller: _otpController,
                prefixIcon: Icons.sms_outlined,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: false,
                  signed: false,
                ),
                hintText: '6-digit code',
                maxLength: 6,
                textInputAction: TextInputAction.done,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                autofocus: !kIsWeb,
                validator: (v) {
                  if (v == null || v.trim().length < 4) return 'Enter SMS code';
                  return null;
                },
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _isLoading || _resendSeconds > 0
                      ? null
                      : () => _sendOtp(isResend: true),
                  child: Text(
                    _resendSeconds > 0
                        ? 'Resend code in ${_resendSeconds}s'
                        : 'Resend code',
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: _isLoading ? null : _handleSignUp,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.pink,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(
                        _otpSent ? 'Verify & continue to sign in' : 'Send verification code',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Already have an account? ', style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: const Text('Sign in', style: TextStyle(color: AppColors.pink, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
