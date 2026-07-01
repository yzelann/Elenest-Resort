import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/responsive.dart';
import '../../../services/api_service.dart';
import '../../../services/realtime_sync_service.dart';
import '../../../utils/constants.dart';
import '../../../widgets/payment/payment_ecosystem_panel.dart';
import 'admin_shared.dart';

class AdminPaymentPanel extends StatefulWidget {
  const AdminPaymentPanel({super.key, this.onDataChanged});

  final VoidCallback? onDataChanged;

  @override
  State<AdminPaymentPanel> createState() => _AdminPaymentPanelState();
}

class _AdminPaymentPanelState extends State<AdminPaymentPanel> {
  final _providerCtrl = TextEditingController();
  final _accountNameCtrl = TextEditingController();
  final _accountNumberCtrl = TextEditingController();
  final _instructionsCtrl = TextEditingController();
  final _qrUriCtrl = TextEditingController();
  bool _active = true;
  bool _loadingMethods = true;
  String? _editingId;
  List<Map<String, dynamic>> _methods = [];

  @override
  void initState() {
    super.initState();
    _loadMethods();
  }

  @override
  void dispose() {
    _providerCtrl.dispose();
    _accountNameCtrl.dispose();
    _accountNumberCtrl.dispose();
    _instructionsCtrl.dispose();
    _qrUriCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMethods() async {
    setState(() => _loadingMethods = true);
    final methods = await ApiService.instance.getPaymentMethods();
    if (!mounted) return;
    setState(() {
      _methods = methods;
      _loadingMethods = false;
    });
  }

  void _clearForm() {
    _editingId = null;
    _providerCtrl.clear();
    _accountNameCtrl.clear();
    _accountNumberCtrl.clear();
    _instructionsCtrl.clear();
    _qrUriCtrl.clear();
    _active = true;
  }

  void _startEdit(Map<String, dynamic> method) {
    setState(() {
      _editingId = method['id'] as String?;
      _providerCtrl.text = method['provider'] as String? ?? '';
      _accountNameCtrl.text = method['account_name'] as String? ?? '';
      _accountNumberCtrl.text = method['account_number'] as String? ?? '';
      _instructionsCtrl.text = method['instructions'] as String? ?? '';
      _qrUriCtrl.text = method['qr_image'] as String? ?? '';
      _active = method['active'] as bool? ?? true;
    });
  }

  Future<void> _saveMethod() async {
    final provider = _providerCtrl.text.trim();
    final accountName = _accountNameCtrl.text.trim();
    final accountNumber = _accountNumberCtrl.text.trim();
    if (provider.isEmpty || accountName.isEmpty || accountNumber.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Provider, account name, and number are required.')),
      );
      return;
    }

    try {
      await ApiService.instance.savePaymentMethod(
        id: _editingId,
        provider: provider,
        accountName: accountName,
        accountNumber: accountNumber,
        instructions: _instructionsCtrl.text.trim(),
        qrImage: _qrUriCtrl.text.trim(),
        active: _active,
        sortOrder: _methods.length,
      );
      _clearForm();
      await _loadMethods();
      widget.onDataChanged?.call();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payment method saved.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save payment method: $e')),
      );
    }
  }

  Future<void> _toggleActive(Map<String, dynamic> method) async {
    final id = method['id'] as String?;
    if (id == null) return;
    final nextActive = !(method['active'] as bool? ?? true);
    try {
      await ApiService.instance.setPaymentMethodActive(id: id, active: nextActive);
      await _loadMethods();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(nextActive ? 'Payment method activated.' : 'Payment method deactivated.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Update failed: $e')),
      );
    }
  }

  Future<void> _deleteMethod(Map<String, dynamic> method) async {
    final id = method['id'] as String?;
    if (id == null) return;
    try {
      await ApiService.instance.deletePaymentMethod(id);
      if (_editingId == id) _clearForm();
      await _loadMethods();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payment method deleted.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Delete failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final twoColumns = context.screenWidth >= AppBreakpoints.tablet;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AdminPageTitle(
                title: 'Payment management',
                subtitle:
                    'Configure QR payment methods for guest bookings and verify uploaded proof of payment.',
              ),
              const SizedBox(height: 24),
              LayoutBuilder(
                builder: (context, constraints) {
                  if (!twoColumns) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildPaymentForm(),
                        const SizedBox(height: 24),
                        _buildConfiguredMethods(),
                      ],
                    );
                  }
                  final gap = 24.0;
                  final colWidth = (constraints.maxWidth - gap) / 2;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: colWidth, child: _buildPaymentForm()),
                      SizedBox(width: gap),
                      SizedBox(width: colWidth, child: _buildConfiguredMethods()),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        PaymentEcosystemPanel(
          role: PaymentPanelRole.admin,
          onDataChanged: widget.onDataChanged,
        ),
        const SizedBox(height: 28),
        const _PaymentHistorySection(),
      ],
    );
  }

  Widget _buildPaymentForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AdminSectionTitle(title: 'Add / edit payment method'),
        const SizedBox(height: 16),
        _LabeledField(label: 'Payment provider *', controller: _providerCtrl, hint: 'e.g. GCash, BDO, LandBank'),
        const SizedBox(height: 12),
        _LabeledField(label: 'Account name *', controller: _accountNameCtrl, hint: 'Account holder name'),
        const SizedBox(height: 12),
        _LabeledField(label: 'Account number *', controller: _accountNumberCtrl, hint: 'Account or mobile number'),
        const SizedBox(height: 12),
        _LabeledField(
          label: 'Payment instructions',
          controller: _instructionsCtrl,
          hint: 'Steps for the guest when paying...',
          maxLines: 4,
        ),
        const SizedBox(height: 12),
        _LabeledField(
          label: 'QR image URI (optional)',
          controller: _qrUriCtrl,
          hint: '../images/payment-qr.svg',
        ),
        const SizedBox(height: 12),
        Text(
          'Or upload QR image',
          style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        OutlinedButton(
          onPressed: () {},
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          ),
          child: Text('Choose file', style: GoogleFonts.poppins(fontSize: 13)),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Checkbox(
              value: _active,
              activeColor: AppColors.pink,
              onChanged: (v) => setState(() => _active = v ?? true),
            ),
            Text(
              'Active (visible to guests)',
              style: GoogleFonts.poppins(fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            AdminPinkButton(label: 'Save payment method', onPressed: _saveMethod),
            AdminPinkButton(
              label: 'Cancel edit',
              onPressed: () => setState(_clearForm),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildConfiguredMethods() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AdminSectionTitle(
          title: 'Configured payment methods',
          subtitle:
              'Guests see active methods during the booking payment step. Deactivated methods are hidden but kept on file.',
        ),
        const SizedBox(height: 16),
        if (_loadingMethods)
          const Center(child: CircularProgressIndicator())
        else if (_methods.isEmpty)
          Text(
            'No payment methods configured yet. Add one using the form above.',
            style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey.shade600),
          )
        else
          for (final method in _methods) ...[
            _ConfiguredMethodCard(
              method: method,
              onEdit: () => _startEdit(method),
              onToggleActive: () => _toggleActive(method),
              onDelete: () => _deleteMethod(method),
            ),
            const SizedBox(height: 14),
          ],
      ],
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({
    required this.label,
    required this.controller,
    required this.hint,
    this.maxLines = 1,
  });

  final String label;
  final TextEditingController controller;
  final String hint;
  final int maxLines;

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
          maxLines: maxLines,
          decoration: InputDecoration(
            hintText: hint,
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
        ),
      ],
    );
  }
}

class _ConfiguredMethodCard extends StatelessWidget {
  const _ConfiguredMethodCard({
    required this.method,
    required this.onEdit,
    required this.onToggleActive,
    required this.onDelete,
  });

  final Map<String, dynamic> method;
  final VoidCallback onEdit;
  final VoidCallback onToggleActive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final provider = method['provider'] as String? ?? '';
    final accountName = method['account_name'] as String? ?? '';
    final accountNumber = method['account_number'] as String? ?? '';
    final instructions = method['instructions'] as String? ?? '';
    final active = method['active'] as bool? ?? true;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                provider,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.dark,
                ),
              ),
              const Spacer(),
              if (active)
                const AdminStatusBadge(
                  label: 'ACTIVE',
                  background: Color(0xFFE8F5E9),
                  foreground: AdminLayout.greenTitle,
                  border: AdminLayout.greenTitle,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Icon(Icons.qr_code_2, color: Colors.grey.shade500, size: 36),
          ),
          const SizedBox(height: 10),
          Text(
            'Account name: $accountName',
            style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade800),
          ),
          const SizedBox(height: 4),
          Text(
            'Account number: $accountNumber',
            style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade800),
          ),
          const SizedBox(height: 8),
          Text(
            instructions,
            style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade700),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              AdminPinkButton(label: 'Edit', compact: true, onPressed: onEdit),
              AdminPinkButton(
                label: active ? 'Deactivate' : 'Activate',
                compact: true,
                onPressed: onToggleActive,
              ),
              AdminPinkButton(label: 'Delete', compact: true, onPressed: onDelete),
            ],
          ),
        ],
      ),
    );
  }
}

class _PaymentHistorySection extends StatefulWidget {
  const _PaymentHistorySection();

  @override
  State<_PaymentHistorySection> createState() => _PaymentHistorySectionState();
}

class _PaymentHistorySectionState extends State<_PaymentHistorySection> {
  List<Map<String, dynamic>> _history = [];
  StreamSubscription<void>? _realtimeSub;
  static final _dateFormat = DateFormat('d MMM yyyy, HH:mm');

  @override
  void initState() {
    super.initState();
    _load();
    _realtimeSub = RealtimeSyncService.instance.subscribeReservations(_load);
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final history = await ApiService.instance.getPaymentHistoryBookings();
    if (mounted) setState(() => _history = history.take(10).toList());
  }

  @override
  Widget build(BuildContext context) {
    if (_history.isEmpty) {
      return Text(
        'No verified payment history yet.',
        style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey.shade600),
      );
    }

    return Column(
      children: [
        for (final booking in _history)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: _HistoryCard(
              name: booking['guest_name'] as String? ?? 'Guest',
              badge: 'PAYMENT APPROVED',
              badgeBg: const Color(0xFFE8F5E9),
              badgeFg: AdminLayout.greenTitle,
              badgeBorder: AdminLayout.greenTitle,
              rows: [
                ('BOOKING STATUS', booking['workflow'] as String? ?? 'confirmed'),
                ('ROOM', booking['room_name'] as String? ?? '—'),
                ('AMOUNT PAID', '₱${((booking['total_price'] as num?) ?? 0).toStringAsFixed(0)}'),
                ('CHECK-IN', _formatDate(booking['check_in'])),
                ('VERIFIED', _formatDate(booking['created_at'])),
              ],
            ),
          ),
      ],
    );
  }

  String _formatDate(dynamic value) {
    final dt = DateTime.tryParse(value?.toString() ?? '');
    return dt != null ? _dateFormat.format(dt) : '—';
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.name,
    required this.badge,
    required this.badgeBg,
    required this.badgeFg,
    required this.badgeBorder,
    required this.rows,
  });

  final String name;
  final String badge;
  final Color badgeBg;
  final Color badgeFg;
  final Color badgeBorder;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AdminLayout.mintCardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AdminLayout.mintCardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdminStatusBadge(
            label: badge,
            background: badgeBg,
            foreground: badgeFg,
            border: badgeBorder,
          ),
          const SizedBox(height: 12),
          Text(
            name,
            style: GoogleFonts.playfairDisplay(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: AppColors.dark,
            ),
          ),
          const SizedBox(height: 8),
          for (final (label, value) in rows) AdminDetailRow(label: label, value: value),
        ],
      ),
    );
  }
}
