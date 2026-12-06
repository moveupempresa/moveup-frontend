import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/api_config.dart';

/// Shows the "confirmar reserva" bottom sheet when the event's organizer has
/// turned on asking for a phone number and/or attached a terms-and-conditions
/// PDF (see Event.requiresPhoneNumber / Event.termsUrl). Returns the phone
/// number to send along with the signup request ('' if none was required),
/// or null if the user backed out - in which case the caller must not sign
/// up. When neither requirement is set, there's nothing to confirm here, so
/// callers should skip calling this and sign up directly.
Future<String?> showReservationConfirmationSheet({
  required BuildContext context,
  required bool requiresPhoneNumber,
  String? termsUrl,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _ReservationConfirmationSheet(
      requiresPhoneNumber: requiresPhoneNumber,
      termsUrl: termsUrl,
    ),
  );
}

class _ReservationConfirmationSheet extends StatefulWidget {
  final bool requiresPhoneNumber;
  final String? termsUrl;

  const _ReservationConfirmationSheet({
    required this.requiresPhoneNumber,
    this.termsUrl,
  });

  @override
  State<_ReservationConfirmationSheet> createState() =>
      _ReservationConfirmationSheetState();
}

class _ReservationConfirmationSheetState
    extends State<_ReservationConfirmationSheet> {
  final _phoneController = TextEditingController();
  bool _acceptedTerms = false;

  bool get _canConfirm =>
      (!widget.requiresPhoneNumber ||
          _phoneController.text.trim().isNotEmpty) &&
      (widget.termsUrl == null || _acceptedTerms);

  Future<void> _openTerms() async {
    final url = widget.termsUrl!;
    final resolved = url.startsWith('http') ? url : ApiConfig.mediaUrl(url);
    final launched = await launchUrl(
      Uri.parse(resolved),
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir el documento')),
      );
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Confirmar reserva',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            if (widget.requiresPhoneNumber) ...[
              const SizedBox(height: 20),
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Número de teléfono',
                  helperText: 'El organizador lo pide para esta reserva',
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
            if (widget.termsUrl != null) ...[
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: _openTerms,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Ver términos y condiciones'),
              ),
              const SizedBox(height: 4),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _acceptedTerms,
                title: const Text(
                  'He leído y acepto los términos y condiciones',
                ),
                onChanged: (v) => setState(() => _acceptedTerms = v ?? false),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _canConfirm
                  ? () => Navigator.pop(
                      context,
                      widget.requiresPhoneNumber
                          ? _phoneController.text.trim()
                          : '',
                    )
                  : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              child: const Text('Confirmar reserva'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              child: const Text('Cancelar'),
            ),
          ],
        ),
      ),
    );
  }
}
