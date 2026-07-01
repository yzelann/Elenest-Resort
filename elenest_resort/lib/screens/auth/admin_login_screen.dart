import 'package:flutter/material.dart';

import '../../models/user_role.dart';
import '../../services/auth_service.dart';
import '../../widgets/alerts/resort_alert.dart';
import '../../widgets/auth/website_auth_layout.dart';

/// Admin login — matches the original Elenest Event Center website layout.
class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  bool _obscure = true;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController();
    _passwordController = TextEditingController();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      if (mounted) await ResortAlert.showMissingFields(context);
      return;
    }
    setState(() => _loading = true);
    try {
      await AuthService.instance.login(
        expectedRole: UserRole.admin,
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;
      AuthService.instance.navigateToRoleHome(UserRole.admin);
    } catch (e) {
      if (!mounted) return;
      await ResortAlert.showAuthError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return WebsiteAuthLayout(
      bannerTitle: 'Admin login',
      bannerSubtitle: 'Sign in to access the Admin Dashboard.',
      cardTitle: 'Admin sign-in',
      cardDescription:
          'Enter your administrator email, then your password below. '
          'Only admins can create an account—use Admin sign up if you need one.',
      form: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WebsiteAuthField(
              label: 'Email',
              controller: _emailController,
              hintText: 'Your email',
              keyboardType: TextInputType.emailAddress,
              validator: (v) {
                if (v == null || !v.contains('@')) return 'Valid email required';
                return null;
              },
            ),
            const SizedBox(height: 18),
            WebsiteAuthField(
              label: 'Password',
              controller: _passwordController,
              hintText: 'Your password',
              obscureText: _obscure,
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: Colors.grey.shade500,
                  size: 20,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
              validator: (v) => v == null || v.length < 6 ? 'Min 6 characters' : null,
            ),
            const SizedBox(height: 24),
            WebsiteAuthButton(
              label: 'Sign In',
              loading: _loading,
              onPressed: _submit,
            ),
          ],
        ),
      ),
      footer: WebsiteAuthFooterLink(
        prefix: 'No admin account yet? ',
        linkLabel: 'Create an admin here.',
        onTap: () => Navigator.pushReplacementNamed(context, AppRoleRoutes.adminSignUp),
      ),
    );
  }
}
