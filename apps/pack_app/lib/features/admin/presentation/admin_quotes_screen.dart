import 'package:adawy_l10n/l10n_x.dart';
import 'package:adawy_ui/adawy_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/pack_admin_repository.dart';

String _two(int v) => v.toString().padLeft(2, '0');

/// Demo admin console: hidden entry from the About tab, pushed as a
/// full-screen route. The PIN is typed per session and sent as a header to
/// the Edge Function — nothing secret lives in the client.
class AdminQuotesScreen extends StatefulWidget {
  final PackAdminRepository repo;
  const AdminQuotesScreen({super.key, required this.repo});

  @override
  State<AdminQuotesScreen> createState() => _AdminQuotesScreenState();
}

class _AdminQuotesScreenState extends State<AdminQuotesScreen> {
  final _pinController = TextEditingController();
  bool _loading = false;
  bool _wrongPin = false;
  bool _networkError = false;
  List<PackAdminQuote>? _quotes;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    setState(() {
      _loading = true;
      _wrongPin = false;
      _networkError = false;
    });
    try {
      final quotes = await widget.repo.fetchQuotes(pin: _pinController.text);
      if (!mounted) return;
      setState(() {
        _quotes = quotes;
        _loading = false;
      });
    } on PackAdminUnauthorized {
      if (!mounted) return;
      setState(() {
        _wrongPin = true;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _networkError = true;
        _loading = false;
      });
    }
  }

  void _copy(String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.str.packAdminCopied)));
  }

  String _fmtDate(int epochMs) {
    final d = DateTime.fromMillisecondsSinceEpoch(epochMs);
    return '${d.year}-${_two(d.month)}-${_two(d.day)} ${_two(d.hour)}:${_two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final str = context.str;
    final scheme = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AdawyAppBar(title: str.packAdminTitle),
      body: _quotes == null ? _lockedBody(str, scheme, tt) : _listBody(str, tt),
    );
  }

  Widget _lockedBody(AppStrings str, ColorScheme scheme, TextTheme tt) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_outline_rounded, size: 40, color: scheme.primary),
            const SizedBox(height: 16),
            SizedBox(
              width: 220,
              child: TextField(
                controller: _pinController,
                obscureText: true,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  labelText: str.packAdminPinLabel,
                  errorText: _wrongPin ? str.packAdminWrongPin : null,
                ),
                onSubmitted: (_) => _unlock(),
              ),
            ),
            if (_networkError) ...[
              const SizedBox(height: 12),
              Text(str.packAdminLoadError,
                  style: tt.bodySmall?.copyWith(color: scheme.error)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _loading ? null : _unlock,
              child: _loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(str.packAdminUnlock),
            ),
          ],
        ),
      ),
    );
  }

  Widget _listBody(AppStrings str, TextTheme tt) {
    final quotes = _quotes!;
    if (quotes.isEmpty) {
      return Center(child: Text(str.packAdminEmpty));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: quotes.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final q = quotes[i];
        return GlassCard(
          onTap: () => _openDetails(q),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(q.reference,
                        style: tt.titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(q.fullName, style: tt.bodySmall),
                  ],
                ),
              ),
              Text(_fmtDate(q.createdAt), style: tt.bodySmall),
            ],
          ),
        );
      },
    );
  }

  void _openDetails(PackAdminQuote q) {
    final str = context.str;
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (_, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text(str.packAdminDetails,
                style: tt.titleSmall?.copyWith(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 4),
            Text(q.reference,
                style: tt.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(_fmtDate(q.createdAt), style: tt.bodySmall),
            const SizedBox(height: 16),
            Text(str.packAdminSpecSection,
                style: tt.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            _DetailRow(str, str.packStepLayers, q.layers.isEmpty ? null : q.layers),
            _DetailRow(str, str.packStepShape, q.shape.isEmpty ? null : q.shape),
            _DetailRow(str, str.packStepSize, q.size.isEmpty ? null : q.size),
            _DetailRow(str, str.packStepMaterial,
                q.material.isEmpty ? null : q.material),
            _DetailRow(str, str.packStepFinish, q.finish.isEmpty ? null : q.finish),
            _DetailRow(str, str.packStepExtras,
                q.extras.isEmpty ? null : q.extras.join(', ')),
            _DetailRow(str, str.packStepQuantity,
                q.quantity.isEmpty ? null : q.quantity),
            _DetailRow(
                str, str.packBuilderFrom, q.product.isEmpty ? str.packAdminNoProduct : q.product),
            const SizedBox(height: 16),
            Text(str.packAdminContactSection,
                style: tt.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            _DetailRow(str, str.packFieldFirstName, q.firstName),
            _DetailRow(str, str.packFieldLastName, q.lastName),
            _DetailRow(str, str.packFieldCompany,
                q.company.isEmpty ? null : q.company),
            _DetailRow(str, str.packFieldCountry,
                q.country.isEmpty ? null : q.country),
            _DetailRow(str, str.packFieldEmail, q.email),
            _DetailRow(str, str.packFieldPhone, q.phone),
            _DetailRow(str, str.packFieldNotes,
                q.notes.isEmpty ? null : q.notes),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _copy(q.phone),
                    icon: const Icon(Icons.phone_rounded, size: 18),
                    label: Text(str.packAdminCopyPhone),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _copy(q.email),
                    icon: const Icon(Icons.alternate_email_rounded, size: 18),
                    label: Text(str.packAdminCopyEmail),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final AppStrings str;
  final String label;
  final String? value;
  const _DetailRow(this.str, this.label, this.value);

  @override
  Widget build(BuildContext context) {
    if (value == null || value!.isEmpty) return const SizedBox.shrink();
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label,
                style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          ),
          Expanded(child: Text(value!, style: tt.bodyMedium)),
        ],
      ),
    );
  }
}
