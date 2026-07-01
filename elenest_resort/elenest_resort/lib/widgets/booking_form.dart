import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../utils/constants.dart';

/// Booking form with date pickers and guest count validation.
class BookingForm extends StatefulWidget {
  const BookingForm({super.key, this.onCheckAvailability});

  final VoidCallback? onCheckAvailability;

  @override
  State<BookingForm> createState() => _BookingFormState();
}

class _BookingFormState extends State<BookingForm> {
  final _formKey = GlobalKey<FormState>();
  final _adultsController = TextEditingController();
  final _childrenController = TextEditingController(text: '0');

  DateTime? _arrival;
  DateTime? _departure;

  @override
  void dispose() {
    _adultsController.dispose();
    _childrenController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isArrival}) async {
    final initial = isArrival
        ? (_arrival ?? DateTime.now())
        : (_departure ?? _arrival?.add(const Duration(days: 1)) ?? DateTime.now().add(const Duration(days: 1)));

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: AppColors.pink,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked == null) return;
    setState(() {
      if (isArrival) {
        _arrival = picked;
        if (_departure != null && !_departure!.isAfter(_arrival!)) {
          _departure = null;
        }
      } else {
        _departure = picked;
      }
    });
  }

  String? _dateLabel(DateTime? date) {
    if (date == null) return null;
    return DateFormat('MMM d, yyyy').format(date);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Checking availability for ${_dateLabel(_arrival)} – ${_dateLabel(_departure)} '
          '(${_adultsController.text} adults, ${_childrenController.text} children)',
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.green,
      ),
    );
    widget.onCheckAvailability?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    'Reserve ',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w300,
                        ),
                  ),
                  Text(
                    'Your Stay',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.pink,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _DateField(
                label: 'Arrival Date',
                value: _dateLabel(_arrival),
                onTap: () => _pickDate(isArrival: true),
                validator: () {
                  if (_arrival == null) return 'Arrival date is required';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              _DateField(
                label: 'Departure Date',
                value: _dateLabel(_departure),
                onTap: () => _pickDate(isArrival: false),
                validator: () {
                  if (_departure == null) return 'Departure date is required';
                  if (_arrival != null &&
                      !_departure!.isAfter(_arrival!)) {
                    return 'Departure must be after arrival';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _adultsController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Adults',
                        hintText: 'Adults',
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Required';
                        }
                        final n = int.tryParse(v);
                        if (n == null || n < 1) return 'Min 1 adult';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _childrenController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Children',
                        hintText: 'Children',
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Required';
                        }
                        final n = int.tryParse(v);
                        if (n == null || n < 0) return 'Min 0';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _submit,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: AppColors.pink,
                ),
                child: const Text(
                  'CHECK AVAILABILITY',
                  style: TextStyle(letterSpacing: 0.8, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
    required this.validator,
  });

  final String label;
  final String? value;
  final VoidCallback onTap;
  final String? Function() validator;

  @override
  Widget build(BuildContext context) {
    return FormField<String>(
      validator: (_) => validator(),
      builder: (state) {
        return InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: label,
              suffixIcon: const Icon(Icons.calendar_today, size: 20),
              errorText: state.errorText,
            ),
            child: Text(
              value ?? 'Select date',
              style: TextStyle(
                color: value == null ? Colors.grey.shade600 : Colors.black87,
              ),
            ),
          ),
        );
      },
    );
  }
}
