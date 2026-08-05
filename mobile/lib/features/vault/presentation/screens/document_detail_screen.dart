import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/db/app_database.dart';
import '../providers/vault_provider.dart';

class DocumentDetailScreen extends ConsumerStatefulWidget {
  const DocumentDetailScreen({super.key, required this.document});

  final LocalDocument document;

  @override
  ConsumerState<DocumentDetailScreen> createState() => _DocumentDetailScreenState();
}

class _DocumentDetailScreenState extends ConsumerState<DocumentDetailScreen> {
  String? _resolvedPath;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadFile();
  }

  Future<void> _loadFile() async {
    try {
      // Re-fetches from the backend (decrypting via CryptoService) if this
      // document's file isn't already cached on this device - e.g. it was
      // synced from another device's upload. FR-VAULT-07: viewing a
      // document's file is itself a step-up-gated action.
      final path = await ref.read(vaultRepositoryProvider).ensureLocalFile(widget.document);
      if (mounted) setState(() => _resolvedPath = path);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not load file: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.document;
    final fields = jsonDecode(doc.extractedFieldsJson) as Map<String, dynamic>;

    return Scaffold(
      appBar: AppBar(title: Text(doc.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.red))
          else if (_resolvedPath == null)
            const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(File(_resolvedPath!), fit: BoxFit.contain),
            ),
          const SizedBox(height: 16),
          _DetailRow(label: 'Type', value: doc.documentType),
          if (doc.expiryDate != null)
            _DetailRow(label: 'Expires', value: doc.expiryDate!.toIso8601String().substring(0, 10)),
          for (final entry in fields.entries) _DetailRow(label: entry.key, value: '${entry.value}'),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: Theme.of(context).textTheme.bodySmall),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
