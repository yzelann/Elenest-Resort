import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/utils/responsive.dart';
import '../../../models/user_role.dart';
import '../../../services/api_service.dart';
import '../../../utils/constants.dart';
import 'admin_shared.dart';

class AdminUsersPanel extends StatefulWidget {
  const AdminUsersPanel({super.key});

  @override
  State<AdminUsersPanel> createState() => _AdminUsersPanelState();
}

class _AdminUsersPanelState extends State<AdminUsersPanel> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  bool _obscurePassword = true;
  UserRole? _selectedRole;
  String? _formError;
  List<Map<String, dynamic>> _staffUsers = [];

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    setState(() => _loading = true);
    try {
      final users = await ApiService.instance.getStaffUsers();
      if (!mounted) return;
      setState(() {
        _staffUsers = users;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showMessage(e.toString().replaceAll('Exception: ', ''));
    }
  }

  Future<void> _saveUser() async {
    final fullName = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    final role = _selectedRole;

    if (fullName.isEmpty || email.isEmpty || password.isEmpty || role == null) {
      setState(() => _formError = 'Please fill in all fields and select a position');
      return;
    }

    setState(() {
      _saving = true;
      _formError = null;
    });

    try {
      await ApiService.instance.createStaffUser(
        fullName: fullName,
        email: email,
        password: password,
        role: role,
      );
      if (!mounted) return;
      _nameCtrl.clear();
      _emailCtrl.clear();
      _passwordCtrl.clear();
      setState(() => _selectedRole = null);
      await _loadUsers();
      if (!mounted) return;
      _showMessage('User saved. Share the email and password with the staff member.');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _formError = e.toString().replaceAll('Exception: ', '');
        _saving = false;
      });
      return;
    }

    if (mounted) setState(() => _saving = false);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Map<String, dynamic>? get _currentAdmin => ApiService.instance.currentUser;

  String _roleLabel(String? role) {
    final parsed = UserRole.fromString(role);
    return switch (parsed) {
      UserRole.admin => 'Administrator',
      UserRole.receptionist => 'Receptionist',
      UserRole.manager => 'Manager',
      _ => role ?? 'Unknown',
    };
  }

  @override
  Widget build(BuildContext context) {
    final twoColumns = context.screenWidth >= AppBreakpoints.tablet;
    final admin = _currentAdmin;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Manage Users',
          style: GoogleFonts.playfairDisplay(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: AppColors.pink,
          ),
        ),
        const SizedBox(height: 24),
        LayoutBuilder(
          builder: (context, constraints) {
            if (!twoColumns) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ProfileCard(admin: admin),
                  const SizedBox(height: 20),
                  const _HowToUseCard(),
                  const SizedBox(height: 20),
                  _CreateUserCard(
                    nameCtrl: _nameCtrl,
                    emailCtrl: _emailCtrl,
                    passwordCtrl: _passwordCtrl,
                    obscurePassword: _obscurePassword,
                    selectedRole: _selectedRole,
                    saving: _saving,
                    error: _formError,
                    onTogglePassword: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    onRoleChanged: (role) => setState(() => _selectedRole = role),
                    onSave: _saveUser,
                  ),
                  const SizedBox(height: 20),
                  _ExistingUsersCard(
                    loading: _loading,
                    users: _staffUsers,
                    roleLabel: _roleLabel,
                  ),
                ],
              );
            }

            final gap = 24.0;
            final colWidth = (constraints.maxWidth - gap) / 2;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: colWidth, child: _ProfileCard(admin: admin)),
                    SizedBox(width: gap),
                    SizedBox(width: colWidth, child: const _HowToUseCard()),
                  ],
                ),
                const SizedBox(height: 24),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: colWidth,
                      child: _CreateUserCard(
                        nameCtrl: _nameCtrl,
                        emailCtrl: _emailCtrl,
                        passwordCtrl: _passwordCtrl,
                        obscurePassword: _obscurePassword,
                        selectedRole: _selectedRole,
                        saving: _saving,
                        error: _formError,
                        onTogglePassword: () =>
                            setState(() => _obscurePassword = !_obscurePassword),
                        onRoleChanged: (role) => setState(() => _selectedRole = role),
                        onSave: _saveUser,
                      ),
                    ),
                    SizedBox(width: gap),
                    SizedBox(
                      width: colWidth,
                      child: _ExistingUsersCard(
                        loading: _loading,
                        users: _staffUsers,
                        roleLabel: _roleLabel,
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.admin});

  final Map<String, dynamic>? admin;

  @override
  Widget build(BuildContext context) {
    return AdminPanel(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AdminSectionTitle(title: 'Current admin profile'),
          const SizedBox(height: 16),
          Text(
            admin?['fullName']?.toString() ?? 'Administrator',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            admin?['email']?.toString() ?? '',
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }
}

class _HowToUseCard extends StatelessWidget {
  const _HowToUseCard();

  @override
  Widget build(BuildContext context) {
    return AdminPanel(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AdminSectionTitle(title: 'How to use'),
          const SizedBox(height: 16),
          Text(
            'Create a user account with email and password, then assign a job or position '
            '(Receptionist or Manager). Give the staff member their login details so they can '
            'sign in on the Receptionist or Manager login page. Receptionists use their login to '
            'open the front-desk dashboard.',
            style: GoogleFonts.poppins(
              fontSize: 13,
              height: 1.55,
              color: Colors.grey.shade800,
            ),
          ),
        ],
      ),
    );
  }
}

class _CreateUserCard extends StatelessWidget {
  const _CreateUserCard({
    required this.nameCtrl,
    required this.emailCtrl,
    required this.passwordCtrl,
    required this.obscurePassword,
    required this.selectedRole,
    required this.saving,
    required this.error,
    required this.onTogglePassword,
    required this.onRoleChanged,
    required this.onSave,
  });

  final TextEditingController nameCtrl;
  final TextEditingController emailCtrl;
  final TextEditingController passwordCtrl;
  final bool obscurePassword;
  final UserRole? selectedRole;
  final bool saving;
  final String? error;
  final VoidCallback onTogglePassword;
  final ValueChanged<UserRole?> onRoleChanged;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return AdminPanel(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AdminSectionTitle(title: 'Create / assign user'),
          const SizedBox(height: 16),
          _UserField(label: 'Full name', controller: nameCtrl, hint: 'Staff full name'),
          const SizedBox(height: 12),
          _UserField(label: 'Email', controller: emailCtrl, hint: 'staff@example.com'),
          const SizedBox(height: 12),
          _UserField(
            label: 'Password',
            controller: passwordCtrl,
            hint: 'Temporary password',
            obscureText: obscurePassword,
            suffixIcon: IconButton(
              tooltip: obscurePassword ? 'Show password' : 'Hide password',
              onPressed: onTogglePassword,
              icon: Icon(
                obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                color: Colors.grey.shade500,
                size: 20,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Job / Position',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<UserRole>(
            initialValue: selectedRole,
            decoration: InputDecoration(
              hintText: 'Select position',
              hintStyle: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade500),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: BorderSide(color: Colors.grey.shade400),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: BorderSide(color: Colors.grey.shade400),
              ),
            ),
            items: const [
              DropdownMenuItem(
                value: UserRole.receptionist,
                child: Text('Receptionist'),
              ),
              DropdownMenuItem(
                value: UserRole.manager,
                child: Text('Manager'),
              ),
            ],
            onChanged: saving ? null : onRoleChanged,
          ),
          if (error != null) ...[
            const SizedBox(height: 10),
            Text(
              error!,
              style: GoogleFonts.poppins(fontSize: 12, color: Colors.red.shade700),
            ),
          ],
          const SizedBox(height: 18),
          AdminPinkButton(
            label: 'Save user',
            onPressed: saving ? null : onSave,
          ),
        ],
      ),
    );
  }
}

class _ExistingUsersCard extends StatelessWidget {
  const _ExistingUsersCard({
    required this.loading,
    required this.users,
    required this.roleLabel,
  });

  final bool loading;
  final List<Map<String, dynamic>> users;
  final String Function(String?) roleLabel;

  @override
  Widget build(BuildContext context) {
    return AdminPanel(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AdminSectionTitle(title: 'Existing user accounts'),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              style: GoogleFonts.poppins(
                fontSize: 12,
                height: 1.5,
                color: Colors.grey.shade700,
              ),
              children: const [
                TextSpan(
                  text:
                      'Staff accounts are saved in Supabase. After creating an account, give the staff member their email and password so they can sign in on the correct login page.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator(color: AppColors.pink)),
            )
          else
            _StaffUsersTable(users: users, roleLabel: roleLabel),
        ],
      ),
    );
  }
}

class _StaffUsersTable extends StatelessWidget {
  const _StaffUsersTable({
    required this.users,
    required this.roleLabel,
  });

  final List<Map<String, dynamic>> users;
  final String Function(String?) roleLabel;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: AdminLayout.lightGreenBorder),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AdminLayout.statPinkBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(7)),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    'Name',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.dark,
                    ),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Text(
                    'Email',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.dark,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'Job / Position',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.dark,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (users.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'No staff accounts yet.',
                style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade600),
              ),
            )
          else
            for (var i = 0; i < users.length; i++)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  border: i < users.length - 1
                      ? Border(bottom: BorderSide(color: Colors.grey.shade200))
                      : null,
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        users[i]['fullName']?.toString() ??
                            users[i]['name']?.toString() ??
                            users[i]['fullname']?.toString() ??
                            '',
                        style: GoogleFonts.poppins(fontSize: 13, color: AppColors.dark),
                      ),
                    ),
                    Expanded(
                      flex: 4,
                      child: Text(
                        users[i]['email']?.toString() ?? '',
                        style: GoogleFonts.poppins(fontSize: 13, color: AppColors.dark),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        roleLabel(users[i]['role']?.toString()),
                        style: GoogleFonts.poppins(fontSize: 13, color: AppColors.dark),
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _UserField extends StatelessWidget {
  const _UserField({
    required this.label,
    required this.controller,
    required this.hint,
    this.obscureText = false,
    this.suffixIcon,
  });

  final String label;
  final TextEditingController controller;
  final String hint;
  final bool obscureText;
  final Widget? suffixIcon;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.dark,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscureText,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade500),
            suffixIcon: suffixIcon,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: BorderSide(color: Colors.grey.shade400),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: BorderSide(color: Colors.grey.shade400),
            ),
          ),
        ),
      ],
    );
  }
}
