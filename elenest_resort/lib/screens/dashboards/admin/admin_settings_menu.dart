import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../models/user_role.dart';
import '../../../services/api_service.dart';
import '../../../services/auth_service.dart';
import '../../../utils/constants.dart';

/// Settings dropdown and dialogs for the admin console header.
class AdminSettingsMenu {
  AdminSettingsMenu._();

  static const _logoutColor = Color(0xFF8B1A3A);

  static String displayUsername(Map<String, dynamic>? user) {
    final fullName = user?['fullName']?.toString().trim();
    if (fullName != null && fullName.isNotEmpty) {
      return fullName.toLowerCase();
    }
    final email = user?['email']?.toString();
    if (email != null && email.contains('@')) {
      return email.split('@').first.toLowerCase();
    }
    return 'admin';
  }

  static Future<void> show(BuildContext context, RenderBox anchor) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final offset = anchor.localToGlobal(Offset.zero);
    final size = anchor.size;
    final username = displayUsername(ApiService.instance.currentUser);

    final position = RelativeRect.fromRect(
      Rect.fromLTWH(offset.dx, offset.dy + size.height + 6, size.width, 0),
      Offset.zero & overlay.size,
    );

    final selected = await showMenu<String>(
      context: context,
      position: position,
      elevation: 12,
      shadowColor: Colors.black26,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: Colors.white,
      constraints: const BoxConstraints(minWidth: 200),
      items: [
        _menuItem('profile', 'Admin Profile'),
        _menuItem('password', 'Change Password'),
        _menuItem('logout', 'Logout ($username)', color: _logoutColor),
      ],
    );

    if (!context.mounted || selected == null) return;

    switch (selected) {
      case 'profile':
        await AdminProfileDialog.show(context);
      case 'password':
        await AdminChangePasswordDialog.show(context);
      case 'logout':
        await AuthService.instance.logout(redirectRole: UserRole.admin);
    }
  }

  static PopupMenuItem<String> _menuItem(
    String value,
    String label, {
    Color? color,
  }) {
    return PopupMenuItem<String>(
      value: value,
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: color ?? AppColors.dark,
        ),
      ),
    );
  }
}

/// View and edit the signed-in admin profile.
class AdminProfileDialog extends StatefulWidget {
  const AdminProfileDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const AdminProfileDialog(),
    );
  }

  @override
  State<AdminProfileDialog> createState() => _AdminProfileDialogState();
}

class _AdminProfileDialogState extends State<AdminProfileDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final String _email;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = ApiService.instance.currentUser;
    _nameCtrl = TextEditingController(text: user?['fullName']?.toString() ?? '');
    _phoneCtrl = TextEditingController(text: user?['phone']?.toString() ?? '');
    _email = user?['email']?.toString() ?? '';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final fullName = _nameCtrl.text.trim();
    if (fullName.isEmpty) {
      setState(() => _error = 'Please enter your name');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await ApiService.instance.updateProfile(
        fullName: fullName,
        phone: _phoneCtrl.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Admin profile updated'),
          backgroundColor: AppColors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 28, 28, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Admin Profile',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.dark,
                ),
              ),
              const SizedBox(height: 20),
              _fieldLabel('Full name'),
              const SizedBox(height: 8),
              _textField(
                controller: _nameCtrl,
                hint: 'Your full name',
                enabled: !_loading,
              ),
              const SizedBox(height: 16),
              _fieldLabel('Email'),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade300, width: 1.5),
                ),
                child: Text(
                  _email,
                  style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700),
                ),
              ),
              const SizedBox(height: 16),
              _fieldLabel('Phone'),
              const SizedBox(height: 8),
              _textField(
                controller: _phoneCtrl,
                hint: 'Phone number (optional)',
                enabled: !_loading,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.red.shade700,
                  ),
                ),
              ],
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _DialogButton(
                    label: 'Cancel',
                    onPressed: _loading ? null : () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  _DialogButton(
                    label: 'Save',
                    onPressed: _loading ? null : _save,
                    loading: _loading,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Change password for the signed-in admin.
class AdminChangePasswordDialog extends StatefulWidget {
  const AdminChangePasswordDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const AdminChangePasswordDialog(),
    );
  }

  @override
  State<AdminChangePasswordDialog> createState() =>
      _AdminChangePasswordDialogState();
}

class _AdminChangePasswordDialogState extends State<AdminChangePasswordDialog> {
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final current = _currentCtrl.text;
    final newPass = _newCtrl.text;
    final confirm = _confirmCtrl.text;

    if (current.isEmpty || newPass.isEmpty || confirm.isEmpty) {
      setState(() => _error = 'Please fill in all fields');
      return;
    }
    if (newPass.length < 6) {
      setState(() => _error = 'New password must be at least 6 characters');
      return;
    }
    if (newPass != confirm) {
      setState(() => _error = 'New passwords do not match');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await AuthService.instance.changePassword(
        currentPassword: current,
        newPassword: newPass,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password updated successfully'),
          backgroundColor: AppColors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 28, 28, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Change Password',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.dark,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Enter your current password and choose a new one.',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  height: 1.5,
                  color: AppColors.dark,
                ),
              ),
              const SizedBox(height: 20),
              _fieldLabel('Current password'),
              const SizedBox(height: 8),
              _passwordField(
                controller: _currentCtrl,
                obscure: _obscureCurrent,
                onToggle: () => setState(() => _obscureCurrent = !_obscureCurrent),
                enabled: !_loading,
              ),
              const SizedBox(height: 16),
              _fieldLabel('New password'),
              const SizedBox(height: 8),
              _passwordField(
                controller: _newCtrl,
                obscure: _obscureNew,
                onToggle: () => setState(() => _obscureNew = !_obscureNew),
                enabled: !_loading,
              ),
              const SizedBox(height: 16),
              _fieldLabel('Confirm new password'),
              const SizedBox(height: 8),
              _passwordField(
                controller: _confirmCtrl,
                obscure: _obscureConfirm,
                onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
                enabled: !_loading,
                onSubmitted: _submit,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.red.shade700,
                  ),
                ),
              ],
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _DialogButton(
                    label: 'Cancel',
                    onPressed: _loading ? null : () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  _DialogButton(
                    label: 'Update',
                    onPressed: _loading ? null : _submit,
                    loading: _loading,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _fieldLabel(String text) {
  return Text(
    text,
    style: GoogleFonts.poppins(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: AppColors.dark,
    ),
  );
}

Widget _textField({
  required TextEditingController controller,
  required String hint,
  required bool enabled,
}) {
  return TextField(
    controller: controller,
    enabled: enabled,
    style: GoogleFonts.poppins(fontSize: 13),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade400),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: _inputBorder(),
      enabledBorder: _inputBorder(),
      focusedBorder: _inputBorder(focused: true),
      disabledBorder: _inputBorder(disabled: true),
      filled: !enabled,
      fillColor: enabled ? null : Colors.grey.shade100,
    ),
  );
}

Widget _passwordField({
  required TextEditingController controller,
  required bool obscure,
  required VoidCallback onToggle,
  required bool enabled,
  VoidCallback? onSubmitted,
}) {
  return TextField(
    controller: controller,
    obscureText: obscure,
    enabled: enabled,
    onSubmitted: onSubmitted != null ? (_) => onSubmitted() : null,
    style: GoogleFonts.poppins(fontSize: 13),
    decoration: InputDecoration(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      suffixIcon: IconButton(
        tooltip: obscure ? 'Show password' : 'Hide password',
        onPressed: enabled ? onToggle : null,
        icon: Icon(
          obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          color: Colors.grey.shade500,
          size: 20,
        ),
      ),
      border: _inputBorder(),
      enabledBorder: _inputBorder(),
      focusedBorder: _inputBorder(focused: true),
    ),
  );
}

OutlineInputBorder _inputBorder({bool focused = false, bool disabled = false}) {
  final color = disabled
      ? Colors.grey.shade300
      : focused
          ? AppColors.pink
          : AppColors.pink;
  return OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: BorderSide(color: color, width: focused ? 2 : 1.5),
  );
}

class _DialogButton extends StatelessWidget {
  const _DialogButton({
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.pink,
        disabledBackgroundColor: AppColors.pink.withValues(alpha: 0.5),
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: loading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
          : Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
    );
  }
}
