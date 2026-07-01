import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/utils/responsive.dart';
import '../services/api_service.dart';
import '../widgets/layout/responsive_content.dart';

/// Booking tab — reservation form with date pickers and validation.
class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _notesController = TextEditingController();

  static const _pink = Color(0xFFD84373);
  static const _green = Color(0xFF2E7D32);
  static const _dark = Color(0xFF22222B);

  List<Map<String, dynamic>> _rooms = [];
  Map<String, dynamic>? _selectedRoom;
  DateTime? _checkIn;
  DateTime? _checkOut;
  int _adults = 2;
  int _children = 0;
  bool _loading = true;
  bool _submitting = false;

  final _dateFormat = DateFormat('dd/MM/yyyy');

  @override
  void initState() {
    super.initState();
    _loadRooms();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadRooms() async {
    final rooms = await ApiService.instance.getRooms();
    if (mounted) {
      setState(() {
        _rooms = rooms;
        _loading = false;
      });
    }
  }

  /// Opens the system date picker for check-in or check-out.
  Future<void> _pickDate({required bool isCheckIn}) async {
    final now = DateTime.now();
    final initial = isCheckIn
        ? (_checkIn ?? now)
        : (_checkOut ?? _checkIn?.add(const Duration(days: 1)) ?? now.add(const Duration(days: 1)));

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );

    if (picked != null) {
      setState(() {
        if (isCheckIn) {
          _checkIn = picked;
          // Reset check-out if it is before new check-in
          if (_checkOut != null && !_checkOut!.isAfter(picked)) {
            _checkOut = null;
          }
        } else {
          _checkOut = picked;
        }
      });
    }
  }

  /// Validates the form and submits the booking via API service.
  Future<void> _submitBooking() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);
    try {
      final nights = _checkOut!.difference(_checkIn!).inDays;
      final price = (_selectedRoom!['price'] as num).toDouble();
      final total = price * nights;

      final result = await ApiService.instance.createBooking(
        roomId: _selectedRoom!['id'] as String,
        roomName: _selectedRoom!['name'] as String,
        checkIn: _checkIn!,
        checkOut: _checkOut!,
        adults: _adults,
        children: _children,
        totalPrice: total,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      );

      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            icon: const Icon(Icons.check_circle, color: _green, size: 48),
            title: const Text('Booking Submitted!'),
            content: Text(
              'Reference: ${result['id']}\n'
              'Room: ${_selectedRoom!['name']}\n'
              'Total: ₱${total.toStringAsFixed(0)}',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        _formKey.currentState!.reset();
        setState(() {
          _selectedRoom = null;
          _checkIn = null;
          _checkOut = null;
          _adults = 2;
          _children = 0;
        });
        _notesController.clear();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Booking failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: _pink));
    }

    return ResponsiveContent(
      padding: EdgeInsets.zero,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, context.bottomNavPadding),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            // Header banner
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5E9),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reserve Your Stay',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: _green,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Select dates, room, and guests to complete your reservation.',
                    style: TextStyle(color: Colors.grey.shade700),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Dark booking panel (matches website design)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: _dark,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _DateTile(
                          label: 'Check-in',
                          value: _checkIn != null
                              ? _dateFormat.format(_checkIn!)
                              : 'Select date',
                          onTap: () => _pickDate(isCheckIn: true),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _DateTile(
                          label: 'Check-out',
                          value: _checkOut != null
                              ? _dateFormat.format(_checkOut!)
                              : 'Select date',
                          onTap: () => _pickDate(isCheckIn: false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _GuestCounter(
                        label: 'Adults',
                        value: _adults,
                        min: 1,
                        onChanged: (v) => setState(() => _adults = v),
                      )),
                      const SizedBox(width: 12),
                      Expanded(child: _GuestCounter(
                        label: 'Children',
                        value: _children,
                        min: 0,
                        onChanged: (v) => setState(() => _children = v),
                      )),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Room dropdown with validation
            DropdownButtonFormField<Map<String, dynamic>>(
              initialValue: _selectedRoom,
              decoration: const InputDecoration(
                labelText: 'Select Room',
                prefixIcon: Icon(Icons.bed),
              ),
              items: _rooms
                  .map(
                    (room) => DropdownMenuItem(
                      value: room,
                      child: Text(
                        '${room['name']} — ₱${room['price']}/night',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setState(() => _selectedRoom = v),
              validator: (value) =>
                  value == null ? 'Please select a room' : null,
            ),
            const SizedBox(height: 12),
            // Hidden validators for dates (validated on submit)
            FormField<DateTime>(
              validator: (_) {
                if (_checkIn == null) return 'Check-in date is required';
                if (_checkOut == null) return 'Check-out date is required';
                if (!_checkOut!.isAfter(_checkIn!)) {
                  return 'Check-out must be after check-in';
                }
                return null;
              },
              builder: (state) {
                if (state.hasError) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      state.errorText!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
            TextFormField(
              controller: _notesController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Special requests (optional)',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 24),
            // Submit button
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _submitting ? null : _submitBooking,
                style: FilledButton.styleFrom(
                  backgroundColor: _pink,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
                child: _submitting
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        'CONFIRM RESERVATION',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(child: Text(value)),
                const Icon(Icons.calendar_today, size: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _GuestCounter extends StatelessWidget {
  const _GuestCounter({
    required this.label,
    required this.value,
    required this.min,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.remove, size: 18),
                onPressed: value > min ? () => onChanged(value - 1) : null,
              ),
              Expanded(
                child: Text('$value', textAlign: TextAlign.center),
              ),
              IconButton(
                icon: const Icon(Icons.add, size: 18),
                onPressed: () => onChanged(value + 1),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
