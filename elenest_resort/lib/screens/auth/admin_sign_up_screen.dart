import 'package:flutter/material.dart';

import '../../core/utils/auth_errors.dart';
import '../../models/user_role.dart';
import '../../services/auth_service.dart';
import '../../widgets/auth/website_auth_layout.dart';

/// Admin registration — matches the original Elenest Event Center website layout.
class AdminSignUpScreen extends StatefulWidget {
  const AdminSignUpScreen({super.key});

  @override
  State<AdminSignUpScreen> createState() => _AdminSignUpScreenState();
}

class _AdminSignUpScreenState extends State<AdminSignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _loading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await AuthService.instance.registerAdmin(
        fullName: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;
      if (AuthService.instance.isLoggedIn) {
        AuthService.instance.navigateToRoleHome(UserRole.admin);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Admin account created! Check your email to confirm, then sign in.',
            ),
          ),
        );
        Navigator.pushReplacementNamed(context, AppRoleRoutes.adminLogin);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(formatAuthError(e)),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return WebsiteAuthLayout(
      bannerTitle: 'Admin Sign Up',
      bannerSubtitle: 'Create an administrator account to access the Admin Dashboard.',
      cardTitle: 'Create Admin Account',
      cardDescription:
          'Use a valid email and a strong password. Your account is saved securely in Supabase.',
      form: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WebsiteAuthField(
              label: 'Full name',
              controller: _nameController,
              hintText: 'Administrator name',
              validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: 18),
            WebsiteAuthField(
              label: 'Email',
              controller: _emailController,
              hintText: 'admin@example.com',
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
              hintText: 'Create a password',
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
              label: 'Create admin',
              loading: _loading,
              onPressed: _submit,
            ),
          ],
        ),
      ),
      footer: WebsiteAuthFooterLink(
        prefix: 'Already have an admin account? ',
        linkLabel: 'Go to admin login.',
        onTap: () => Navigator.pushReplacementNamed(context, AppRoleRoutes.adminLogin),
      ),
    );
  }
}
