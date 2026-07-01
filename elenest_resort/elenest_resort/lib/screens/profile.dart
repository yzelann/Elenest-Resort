import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/utils/responsive.dart';
import '../services/api_service.dart';

/// Profile tab — view/edit user info, booking history, and sign out.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.onLogout});

  final VoidCallback onLogout;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _pink = Color(0xFFD84373);
  static const _green = Color(0xFF2E7D32);

  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _phoneController;

  List<Map<String, dynamic>> _bookings = [];
  bool _loadingHistory = true;
  bool _saving = false;
  bool _editing = false;

  final _dateFormat = DateFormat('MMM d, yyyy');

  @override
  void initState() {
    super.initState();
    final user = ApiService.instance.currentUser;
    _nameController = TextEditingController(text: user?['fullName'] as String? ?? '');
    _phoneController = TextEditingController(text: user?['phone'] as String? ?? '');
    _loadHistory();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final history = await ApiService.instance.getBookingHistory();
    if (mounted) {
      setState(() {
        _bookings = history;
        _loadingHistory = false;
      });
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    await ApiService.instance.updateProfile(
      fullName: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
    );
    if (mounted) {
      setState(() {
        _saving = false;
        _editing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully')),
      );
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('You will need to sign in again to book.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sign out')),
        ],
      ),
    );

    if (confirm == true) {
      await ApiService.instance.logout();
      widget.onLogout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiService.instance.currentUser;
    final email = user?['email'] as String? ?? '';

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, context.bottomNavPadding),
      children: [
        // Profile header card
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 44,
                  backgroundColor: const Color(0xFFE8F5E9),
                  child: Text(
                    (_nameController.text.isNotEmpty
                            ? _nameController.text[0]
                            : 'G')
                        .toUpperCase(),
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: _pink,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _nameController.text,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                Text(email, style: TextStyle(color: Colors.grey.shade600)),
                const SizedBox(height: 8),
                Chip(
                  label: Text(user?['role'] as String? ?? 'guest'),
                  backgroundColor: const Color(0xFFE8F5E9),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        // Edit profile form
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Personal Details',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: _green,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: Icon(_editing ? Icons.close : Icons.edit),
                        onPressed: () => setState(() => _editing = !_editing),
                      ),
                    ],
                  ),
                  TextFormField(
                    controller: _nameController,
                    enabled: _editing,
                    decoration: const InputDecoration(
                      labelText: 'Full name',
                      prefixIcon: Icon(Icons.person),
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Name is required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phoneController,
                    enabled: _editing,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone number',
                      prefixIcon: Icon(Icons.phone),
                      hintText: '09XXXXXXXXX',
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return 'Phone is required';
                      if (!RegExp(r'^09\d{9}$').hasMatch(v.trim())) {
                        return 'Enter valid PH mobile (09XXXXXXXXX)';
                      }
                      return null;
                    },
                  ),
                  if (_editing) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _saving ? null : _saveProfile,
                        style: FilledButton.styleFrom(backgroundColor: _pink),
                        child: _saving
                            ? const CircularProgressIndicator(color: Colors.white)
                            : const Text('Save Changes'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        // Booking history section
        Text(
          'Booking History',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: _green,
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 8),
        if (_loadingHistory)
          const Center(child: CircularProgressIndicator(color: _pink))
        else if (_bookings.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'No bookings yet',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              ),
            ),
          )
        else
          ..._bookings.map(
            (b) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.event, color: _pink),
                title: Text(b['room_name'] as String? ?? 'Room'),
                subtitle: Text(
                  '${_dateFormat.format(DateTime.parse(b['check_in'] as String))} – '
                  '${_dateFormat.format(DateTime.parse(b['check_out'] as String))}\n'
                  'Status: ${b['status']}',
                ),
                isThreeLine: true,
                trailing: Text(
                  '₱${b['total_price']}',
                  style: const TextStyle(
                    color: _pink,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 24),
        // Sign out button
        OutlinedButton.icon(
          onPressed: _logout,
          icon: const Icon(Icons.logout, color: Colors.red),
          label: const Text('Sign out', style: TextStyle(color: Colors.red)),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 48),
            side: const BorderSide(color: Colors.red),
          ),
        ),
      ],
    );
  }
}
