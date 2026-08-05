import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/providers.dart';
import '../providers/vault_provider.dart';
import 'add_document_screen.dart';
import 'document_detail_screen.dart';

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

/// Step-up gate first (FR-VAULT-07: "require step-up biometric/PIN auth to
/// open the Vault"), document list after. The biometric/PIN *prompt* UI
/// itself isn't built yet (see mobile/README.md) - what IS real here is
/// the underlying cryptographic step-up handshake this "Unlock" button
/// triggers (StepUpService: Ed25519 challenge/sign/verify against the
/// backend), which is the part that actually gates file access server-
/// side regardless of what UI sits in front of it.
class VaultScreen extends ConsumerStatefulWidget {
  const VaultScreen({super.key});

  @override
  ConsumerState<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends ConsumerState<VaultScreen> {
  bool _unlocked = false;
  bool _unlocking = false;
  String? _error;

  Future<void> _unlock() async {
    setState(() {
      _unlocking = true;
      _error = null;
    });
    try {
      // Always run the real challenge/sign/verify handshake on unlock,
      // regardless of whether there's a pending file to sync right now -
      // "unlocking" should mean "proved device possession," not just
      // "happened to have something to upload." sync() afterward pulls
      // metadata and pushes/uploads anything pending using that token.
      await ref.read(stepUpServiceProvider).getValidToken();
      await ref.read(vaultRepositoryProvider).sync();
      if (mounted) setState(() => _unlocked = true);
    } catch (e) {
      final message = e is ApiException ? e.message : 'Could not unlock Vault: $e';
      if (mounted) setState(() => _error = message);
    } finally {
      if (mounted) setState(() => _unlocking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_unlocked) {
      return Scaffold(
        appBar: AppBar(title: const Text('Vault')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, size: 64, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 16),
                const Text(
                  'Your documents need a fresh check every time, even if the app is already open.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                if (_error != null) ...[
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                  const SizedBox(height: 12),
                ],
                FilledButton(
                  key: const Key('unlock-vault-button'),
                  onPressed: _unlocking ? null : _unlock,
                  child: _unlocking
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Unlock Vault'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final documentsAsync = ref.watch(documentsStreamProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Vault')),
      body: documentsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Something went wrong: $err')),
        data: (documents) {
          if (documents.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No documents yet. Add one with the + button below.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.builder(
            itemCount: documents.length,
            itemBuilder: (context, index) {
              final doc = documents[index];
              return ListTile(
                leading: const Icon(Icons.description_outlined),
                title: Text(doc.title),
                subtitle: Text(_typeLabels[doc.documentType] ?? doc.documentType),
                trailing: doc.expiryDate != null
                    ? Text('Exp. ${doc.expiryDate!.toIso8601String().substring(0, 10)}')
                    : null,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => DocumentDetailScreen(document: doc)),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('add-document-fab'),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const AddDocumentScreen()),
        ),
        child: const Icon(Icons.add),
      ),
    );
  }
}
