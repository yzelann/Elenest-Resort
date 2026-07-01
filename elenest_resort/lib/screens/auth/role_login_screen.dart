import 'dart:async';

import 'package:flutter/material.dart';



import '../../models/user_role.dart';

import '../../services/auth_service.dart';

import '../../utils/constants.dart';

import '../../widgets/alerts/resort_alert.dart';

import '../../widgets/auth/auth_layout.dart';



/// Role-specific secure login screen.

class RoleLoginScreen extends StatefulWidget {

  const RoleLoginScreen({super.key, required this.role});



  final UserRole role;



  @override

  State<RoleLoginScreen> createState() => _RoleLoginScreenState();

}



class _RoleLoginScreenState extends State<RoleLoginScreen>

    with WidgetsBindingObserver {

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _emailController;

  late final TextEditingController _passwordController;

  bool _obscure = true;

  bool _loading = false;

  bool _facebookLoading = false;

  bool _showRegisteredBanner = false;

  bool _routeArgsApplied = false;



  @override

  void initState() {

    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _emailController = TextEditingController();

    _passwordController = TextEditingController();



    AuthService.instance.onOAuthError = _onOAuthError;

    AuthService.instance.onOAuthFlowEnded = _onOAuthFlowEnded;

    unawaited(AuthService.instance.refreshOAuthProviders());

  }



  @override

  void didChangeDependencies() {

    super.didChangeDependencies();

    if (_routeArgsApplied) return;

    _routeArgsApplied = true;



    final args = ModalRoute.of(context)?.settings.arguments;

    if (args is Map) {

      final email = args['email']?.toString().trim();

      if (email != null && email.isNotEmpty) {

        _emailController.text = email;

      }

      _showRegisteredBanner = args['registered'] == true;

    } else if (args is String && args.trim().isNotEmpty) {

      _emailController.text = args.trim();

    }

  }



  @override

  void dispose() {

    WidgetsBinding.instance.removeObserver(this);

    if (AuthService.instance.onOAuthError == _onOAuthError) {

      AuthService.instance.onOAuthError = null;

    }

    if (AuthService.instance.onOAuthFlowEnded == _onOAuthFlowEnded) {

      AuthService.instance.onOAuthFlowEnded = null;

    }

    _emailController.dispose();

    _passwordController.dispose();

    super.dispose();

  }



  @override

  void didChangeAppLifecycleState(AppLifecycleState state) {

    if (state == AppLifecycleState.resumed &&

        _facebookLoading &&

        !AuthService.instance.isLoggedIn) {

      AuthService.instance.cancelPendingOAuth();

    }

  }



  void _onOAuthError(Object error) {

    if (!mounted) return;

    ResortAlert.showAuthError(context, error);

  }



  void _onOAuthFlowEnded() {

    if (mounted) setState(() => _facebookLoading = false);

  }



  Future<void> _submit() async {

    if (!_formKey.currentState!.validate()) {

      if (mounted) await ResortAlert.showMissingFields(context);

      return;

    }

    setState(() => _loading = true);

    try {

      await AuthService.instance.login(

        expectedRole: widget.role,

        email: _emailController.text.trim(),

        password: _passwordController.text,

      );

      if (!mounted) return;

      AuthService.instance.navigateToRoleHome(widget.role);

    } catch (e) {

      if (!mounted) return;

      await ResortAlert.showAuthError(context, e);

    } finally {

      if (mounted) setState(() => _loading = false);

    }

  }



  Future<void> _signInWithFacebook() async {

    setState(() => _facebookLoading = true);

    try {

      await AuthService.instance.loginWithFacebook(

        expectedRole: widget.role,

      );

    } catch (e) {

      if (!mounted) return;

      AuthService.instance.cancelPendingOAuth();

      await ResortAlert.showAuthError(context, e);

    }

  }



  @override

  Widget build(BuildContext context) {

    final isCustomer = widget.role == UserRole.customer;



    return AuthLayout(

      heading: isCustomer ? 'Welcome back' : '${widget.role.label} Portal',

      subheading: isCustomer

          ? 'Sign in to your Elenest account'

          : 'Secure ${widget.role.label.toLowerCase()} access only',

      showBack: true,

      onBack: () => Navigator.pushNamedAndRemoveUntil(

        context,

        AppRoleRoutes.landing,

        (route) => false,

      ),

      child: Form(

        key: _formKey,

        child: Column(

          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [

            if (_showRegisteredBanner && isCustomer) ...[

              Container(

                padding: const EdgeInsets.all(12),

                decoration: BoxDecoration(

                  color: AppColors.green.withValues(alpha: 0.12),

                  borderRadius: BorderRadius.circular(12),

                  border: Border.all(color: AppColors.green.withValues(alpha: 0.35)),

                ),

                child: Row(

                  children: [

                    Icon(Icons.check_circle_outline, color: AppColors.green),

                    const SizedBox(width: 10),

                    Expanded(

                      child: Text(

                        'Phone verified and account created. Sign in with your email and password.',

                        style: TextStyle(color: Colors.grey.shade800, fontSize: 13),

                      ),

                    ),

                  ],

                ),

              ),

              const SizedBox(height: 12),

            ],

            AuthTextField(

              label: 'EMAIL ADDRESS',

              controller: _emailController,

              hintText: 'you@email.com',

              prefixIcon: Icons.mail_outline,

              keyboardType: TextInputType.emailAddress,

              validator: (v) {

                if (v == null || !v.contains('@')) return 'Valid email required';

                return null;

              },

            ),

            const SizedBox(height: 12),

            AuthTextField(

              label: 'PASSWORD',

              controller: _passwordController,

              obscureText: _obscure,

              prefixIcon: Icons.lock_outline,

              suffixIcon: IconButton(

                icon: Icon(_obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined),

                onPressed: () => setState(() => _obscure = !_obscure),

              ),

              validator: (v) => v == null || v.length < 6 ? 'Min 6 characters' : null,

            ),

            if (isCustomer)

              Align(

                alignment: Alignment.centerRight,

                child: TextButton(

                  onPressed: () {},

                  child: const Text('Forgot password?', style: TextStyle(color: AppColors.pink)),

                ),

              ),

            const SizedBox(height: 8),

            SizedBox(

              height: 48,

              child: FilledButton(

                onPressed: _loading ? null : _submit,

                style: FilledButton.styleFrom(

                  backgroundColor: _accent(widget.role),

                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),

                ),

                child: _loading

                    ? const SizedBox(

                        width: 22,

                        height: 22,

                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),

                      )

                    : Text('Sign In as ${widget.role.label}',

                        style: const TextStyle(fontWeight: FontWeight.w700)),

              ),

            ),

            if (isCustomer) ...[

              const SizedBox(height: 12),

              const AuthDivider(),

              const SizedBox(height: 10),

              FacebookSignInButton(

                loading: _facebookLoading,

                onPressed: _loading || _facebookLoading ? null : _signInWithFacebook,

              ),

              const SizedBox(height: 12),

              Row(

                mainAxisAlignment: MainAxisAlignment.center,

                children: [

                  Text('Don\'t have an account? ', style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),

                  GestureDetector(

                    onTap: () => Navigator.pushNamed(context, AppRoleRoutes.customerSignUp),

                    child: const Text('Sign up', style: TextStyle(color: AppColors.pink, fontWeight: FontWeight.w700)),

                  ),

                ],

              ),

            ],

          ],

        ),

      ),

    );

  }



  Color _accent(UserRole role) {

    switch (role) {

      case UserRole.customer:

        return AppColors.pink;

      case UserRole.receptionist:

        return AppColors.green;

      case UserRole.manager:

        return const Color(0xFF1565C0);

      case UserRole.admin:

        return AppColors.dark;

    }

  }

}


