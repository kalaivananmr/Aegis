import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../providers/vault_provider.dart';

const _documentTypes = [
  'aadhaar',
  'pan',
  'passport',
  'driving_licence',
  'voter_id',
  'ration_card',
  'insurance',
  'vehicle',
  'bank_detail',
  'card',
  'medical',
  'education',
  'property',
  'contact',
  'other',
];
const _typeLabels = {
  'aadhaar': 'Aadhaar Card',
  'pan': 'PAN Card',
  'passport': 'Passport',
  'driving_licence': 'Driving Licence',
  'voter_id': 'Voter ID',
  'ration_card': 'Ration Card',
  'insurance': 'Insurance',
  'vehicle': 'Vehicle Document',
  'bank_detail': 'Bank Detail',
  'card': 'Credit/Debit Card',
  'medical': 'Medical Record',
  'education': 'Educational Certificate',
  'property': 'Property Document',
  'contact': 'Important Contact',
  'other': 'Other',
};

/// No OCR yet (see mobile/README.md) - this is the documented manual-entry
/// path (docs/03-prd.md: "Manual-entry fallback if OCR fails entirely" -
/// here it's the primary path, not just a fallback, until ML Kit lands).
class AddDocumentScreen extends ConsumerStatefulWidget {
  const AddDocumentScreen({super.key});

  @override
  ConsumerState<AddDocumentScreen> createState() => _AddDocumentScreenState();
}

class _AddDocumentScreenState extends ConsumerState<AddDocumentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _numberController = TextEditingController();
  String _type = 'aadhaar';
  DateTime? _expiryDate;
  File? _imageFile;
  bool _saving = false;

  @override
  void dispose() {
    _titleController.dispose();
    _numberController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final picked = await ImagePicker().pickImage(source: source, imageQuality: 85);
    if (picked != null) {
      setState(() => _imageFile = File(picked.path));
    }
  }

  Future<void> _pickExpiryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 365)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365 * 30)),
    );
    if (picked != null) setState(() => _expiryDate = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_imageFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a photo of the document first')),
      );
      return;
    }
    setState(() => _saving = true);

    await ref.read(vaultRepositoryProvider).addDocument(
          documentType: _type,
          title: _titleController.text.trim(),
          extractedFields: {
            if (_numberController.text.trim().isNotEmpty) 'number': _numberController.text.trim(),
          },
          expiryDate: _expiryDate,
          imageFile: _imageFile!,
        );

    unawaited(ref.read(vaultSyncProvider.notifier).sync());

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Document')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ImagePickerCard(imageFile: _imageFile, onPick: _pickImage),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  key: const Key('document-type-field'),
                  initialValue: _type,
                  decoration: const InputDecoration(labelText: 'Document type', border: OutlineInputBorder()),
                  items: _documentTypes
                      .map((t) => DropdownMenuItem(value: t, child: Text(_typeLabels[t]!)))
                      .toList(),
                  onChanged: (v) => setState(() => _type = v ?? _type),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('document-title-field'),
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Title',
                    hintText: 'e.g. My Aadhaar Card',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter a title' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('document-number-field'),
                  controller: _numberController,
                  decoration: const InputDecoration(
                    labelText: 'Document number (optional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  key: const Key('document-expiry-field'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    _expiryDate == null
                        ? 'No expiry date'
                        : 'Expires ${_expiryDate!.toIso8601String().substring(0, 10)}',
                  ),
                  trailing: const Icon(Icons.calendar_today_outlined),
                  onTap: _pickExpiryDate,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  key: const Key('save-document-button'),
                  onPressed: _saving ? null : _save,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: _saving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ImagePickerCard extends StatelessWidget {
  const _ImagePickerCard({required this.imageFile, required this.onPick});

  final File? imageFile;
  final void Function(ImageSource source) onPick;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (imageFile != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(imageFile!, height: 180, fit: BoxFit.cover),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('pick-camera-button'),
                onPressed: () => onPick(ImageSource.camera),
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Camera'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('pick-gallery-button'),
                onPressed: () => onPick(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Gallery'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
