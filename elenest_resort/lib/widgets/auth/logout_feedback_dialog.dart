import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../utils/constants.dart';

/// Feedback collected before a customer is allowed to log out.
class LogoutFeedbackData {
  const LogoutFeedbackData({
    required this.rating,
    required this.comment,
    this.imageBytes,
    this.imageFileName,
  });

  final double rating;
  final String comment;
  final Uint8List? imageBytes;
  final String? imageFileName;
}

/// Required star rating and comment before logout; photo is optional.
class LogoutFeedbackDialog extends StatefulWidget {
  const LogoutFeedbackDialog({super.key});

  static Future<LogoutFeedbackData?> show(BuildContext context) {
    return showDialog<LogoutFeedbackData>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const LogoutFeedbackDialog(),
    );
  }

  @override
  State<LogoutFeedbackDialog> createState() => _LogoutFeedbackDialogState();
}

class _LogoutFeedbackDialogState extends State<LogoutFeedbackDialog> {
  final _commentController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  int _rating = 0;
  String? _imageFileName;
  Uint8List? _imageBytes;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
      allowMultiple: false,
      withData: true,
    );

    if (!mounted || result == null || result.files.isEmpty) return;

    final file = result.files.single;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not read the selected image. Try again.')),
      );
      return;
    }

    setState(() {
      _imageFileName = file.name;
      _imageBytes = bytes;
    });
  }

  void _submit() {
    if (_rating < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a star rating from 1 to 5')),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    Navigator.pop(
      context,
      LogoutFeedbackData(
        rating: _rating.toDouble(),
        comment: _commentController.text.trim(),
        imageBytes: _imageBytes,
        imageFileName: _imageFileName,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Before you log out'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Share your experience at Elenest Resort. A rating and comment are required to log out.',
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                ),
                const SizedBox(height: 16),
                const Text('Your rating', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Row(
                  children: List.generate(
                    5,
                    (index) {
                      final starValue = index + 1;
                      return IconButton(
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          starValue <= _rating ? Icons.star : Icons.star_border,
                          color: Colors.amber,
                          size: 32,
                        ),
                        onPressed: () => setState(() => _rating = starValue),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _commentController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Comment *',
                    hintText: 'Tell us about your stay...',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Comment is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                const Text('Upload photo (optional)', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _pickImage,
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(_imageFileName == null ? 'Choose image' : 'Change image'),
                ),
                if (_imageBytes != null) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      _imageBytes!,
                      height: 120,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  if (_imageFileName != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        _imageFileName!,
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(backgroundColor: AppColors.pink),
          child: const Text('Submit & log out'),
        ),
      ],
    );
  }
}
