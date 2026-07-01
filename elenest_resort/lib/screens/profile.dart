import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/utils/responsive.dart';
import '../models/user_role.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/realtime_sync_service.dart';
import '../widgets/auth/logout_feedback_dialog.dart';
import '../widgets/booking/booking_history_detail_dialog.dart';
import '../utils/constants.dart';

/// Customer profile — avatar, details, password, bookings, logout.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _emailController;

  List<Map<String, dynamic>> _bookings = [];
  bool _loadingHistory = true;
  bool _saving = false;
  bool _loggingOut = false;
  bool _editing = false;
  String? _avatarUrl;
  StreamSubscription<void>? _realtimeSub;

  final _dateFormat = DateFormat('MMM d, yyyy');

  @override
  void initState() {
    super.initState();
    _syncFromUser();
    _loadHistory();
    _realtimeSub =
        RealtimeSyncService.instance.subscribeReservations(_loadHistory);
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  void _syncFromUser() {
    final user = ApiService.instance.currentUser;
    _nameController = TextEditingController(text: user?['fullName'] as String? ?? '');
    _phoneController = TextEditingController(text: user?['phone'] as String? ?? '');
    _emailController = TextEditingController(text: user?['email'] as String? ?? '');
    _avatarUrl = user?['avatarUrl'] as String?;
  }

  Future<void> _loadHistory() async {
    final history = await ApiService.instance.getBookingHistory();
    if (mounted) setState(() { _bookings = history; _loadingHistory = false; });
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    await ApiService.instance.updateProfile(
      fullName: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
      avatarUrl: _avatarUrl,
    );
    if (mounted) {
      setState(() { _saving = false; _editing = false; });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated'), backgroundColor: AppColors.green),
      );
    }
  }

  Future<void> _changePassword() async {
    final current = TextEditingController();
    final newPass = TextEditingController();
    final confirm = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: current, obscureText: true, decoration: const InputDecoration(labelText: 'Current password')),
            TextField(controller: newPass, obscureText: true, decoration: const InputDecoration(labelText: 'New password')),
            TextField(controller: confirm, obscureText: true, decoration: const InputDecoration(labelText: 'Confirm password')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Update')),
        ],
      ),
    );

    if (ok != true) return;
    if (newPass.text.length < 6) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('New password must be at least 6 characters')),
        );
      }
      return;
    }
    if (newPass.text != confirm.text) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Passwords do not match')),
        );
      }
      return;
    }

    try {
      await AuthService.instance.changePassword(
        currentPassword: current.text,
        newPassword: newPass.text,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Password updated in Supabase. Use the new password on web and mobile.',
            ),
            backgroundColor: AppColors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _logout() async {
    if (_loggingOut) return;

    final feedback = await LogoutFeedbackDialog.show(context);
    if (feedback == null || !mounted) return;

    setState(() => _loggingOut = true);
    try {
      await ApiService.instance.submitLogoutFeedback(
        rating: feedback.rating,
        comment: feedback.comment,
        imageBytes: feedback.imageBytes,
        imageFileName: feedback.imageFileName,
      );
      await AuthService.instance.logout(redirectRole: UserRole.customer);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  void _pickAvatar() {
    setState(() {
      _avatarUrl = AppNetworkImages.logo;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile photo updated (demo)')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final initial = _nameController.text.isNotEmpty ? _nameController.text[0].toUpperCase() : 'G';

    return ListView(
      padding: EdgeInsets.fromLTRB(12, 12, 12, context.bottomNavPadding),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 40,
                      backgroundColor: AppColors.pink.withValues(alpha: 0.12),
                      backgroundImage: (_avatarUrl != null && _avatarUrl!.isNotEmpty)
                          ? NetworkImage(_avatarUrl!)
                          : null,
                      child: (_avatarUrl == null || _avatarUrl!.isEmpty)
                          ? Text(initial, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: AppColors.pink))
                          : null,
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: IconButton.filled(
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.pink,
                          minimumSize: const Size(32, 32),
                          padding: EdgeInsets.zero,
                        ),
                        icon: const Icon(Icons.camera_alt, size: 16),
                        onPressed: _pickAvatar,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(_nameController.text, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                Text(_emailController.text, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                const SizedBox(height: 6),
                Chip(
                  label: const Text('Customer', style: TextStyle(fontSize: 11)),
                  backgroundColor: AppColors.green.withValues(alpha: 0.12),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('Personal Information', style: TextStyle(fontWeight: FontWeight.bold)),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () => setState(() => _editing = !_editing),
                        icon: Icon(_editing ? Icons.close : Icons.edit, size: 18),
                        label: Text(_editing ? 'Cancel' : 'Edit Profile'),
                      ),
                    ],
                  ),
                  TextFormField(
                    controller: _nameController,
                    enabled: _editing,
                    decoration: const InputDecoration(labelText: 'Full name', isDense: true),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _emailController,
                    enabled: false,
                    decoration: const InputDecoration(labelText: 'Email', isDense: true),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _phoneController,
                    enabled: _editing,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone number', isDense: true),
                    validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  if (_editing) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _saving ? null : _saveProfile,
                        child: _saving
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Text('Save Changes'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            dense: true,
            leading: const Icon(Icons.lock_outline, color: AppColors.pink),
            title: const Text('Change Password', style: TextStyle(fontWeight: FontWeight.w600)),
            trailing: const Icon(Icons.chevron_right),
            onTap: _changePassword,
          ),
        ),
        const SizedBox(height: 8),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Text('Booking History', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        const SizedBox(height: 6),
        if (_loadingHistory)
          const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
        else if (_bookings.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No bookings yet', textAlign: TextAlign.center),
            ),
          )
        else
          ..._bookings.map(
            (b) => Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.event, color: AppColors.pink),
                title: Text(b['room_name'] as String? ?? 'Room', style: const TextStyle(fontSize: 14)),
                subtitle: Text(
                  '${_dateFormat.format(DateTime.parse(b['check_in'] as String))} – '
                  '${_dateFormat.format(DateTime.parse(b['check_out'] as String))}\n'
                  'Status: ${b['status']}',
                  style: const TextStyle(fontSize: 12),
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right, color: AppColors.pink),
                onTap: () => BookingHistoryDetailDialog.show(context, b),
              ),
            ),
          ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _loggingOut ? null : _logout,
          icon: _loggingOut
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.red),
                )
              : const Icon(Icons.logout, color: Colors.red),
          label: Text(
            _loggingOut ? 'Logging out...' : 'Logout',
            style: const TextStyle(color: Colors.red),
          ),
          style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 44)),
        ),
      ],
    );
  }
}
