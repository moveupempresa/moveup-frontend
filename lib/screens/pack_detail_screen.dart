import 'package:flutter/material.dart';
import '../widgets/atryum_card.dart';
import '../widgets/atryum_controls.dart';

import '../config/api_config.dart';
import '../models/pack.dart';
import '../models/session.dart';
import '../services/auth_service.dart';
import '../services/registration_service.dart';
import '../utils/calendar.dart';
import '../utils/session_format.dart';
import '../widgets/reservation_confirmation_sheet.dart';
import '../widgets/sessions_section.dart';
import '../widgets/signup_action_button.dart';
import 'payment_screen.dart';

IconData _packPaymentIcon(PaymentType type) => switch (type) {
  PaymentType.online => Icons.open_in_new,
  PaymentType.offline => Icons.money,
  PaymentType.bizum => Icons.phone_android,
  PaymentType.bankTransfer => Icons.account_balance,
};

String _packPaymentTooltip(PaymentType type) => switch (type) {
  PaymentType.online => 'Pagar en plataforma externa',
  PaymentType.offline => 'Pago en efectivo',
  PaymentType.bizum => 'Pagar por Bizum',
  PaymentType.bankTransfer => 'Pagar por transferencia',
};

/// Full-page detail for a pack, opened by a student tapping its (closed)
/// card on the event detail screen. Shows everything about the pack -
/// place/date/time of every session it includes, price and payment method -
/// and is where reserving (and, for self-pay packs, paying) actually
/// happens, instead of inline in the collapsed card.
class PackDetailScreen extends StatefulWidget {
  final String token;
  final String eventId;
  final String eventTitle;
  final String eventLocation;
  final Pack pack;
  final List<Session> sessions;
  final String organizerName;
  final bool requiresPhoneNumber;
  final String? termsUrl;

  const PackDetailScreen({
    super.key,
    required this.token,
    required this.eventId,
    required this.eventTitle,
    required this.eventLocation,
    required this.pack,
    required this.sessions,
    required this.organizerName,
    this.requiresPhoneNumber = false,
    this.termsUrl,
  });

  @override
  State<PackDetailScreen> createState() => _PackDetailScreenState();
}

class _PackDetailScreenState extends State<PackDetailScreen> {
  late bool _isSignedUp = widget.pack.isSignedUp;
  late bool _isPending = widget.pack.isPending;
  late bool _isAwaitingPayment = widget.pack.isAwaitingPayment;
  late bool _isWaitlisted = widget.pack.isWaitlisted;
  late final Set<String> _selectedSessionIds = widget.pack.mySelectedSessionIds
      .toSet();
  bool _isLoading = false;

  bool get _isCommitted => _isSignedUp || _isPending || _isAwaitingPayment;
  bool get _isCustomizable => widget.pack.packType == PackType.customizable;

  List<Session> get _candidateSessions => widget.pack.sessionIds
      .map((id) => widget.sessions.where((s) => s.id == id).firstOrNull)
      .whereType<Session>()
      .toList();

  // A fixed pack's reservation covers every one of its sessions; a
  // customizable one only covers whichever the student actually picked.
  List<Session> get _myReservedSessions {
    final ids = _isCustomizable
        ? _selectedSessionIds
        : widget.pack.sessionIds.toSet();
    return widget.sessions.where((s) => ids.contains(s.id)).toList();
  }

  Future<void> _addToCalendar() async {
    try {
      await addSessionsToDeviceCalendar(
        eventTitle: widget.eventTitle,
        eventLocation: widget.eventLocation,
        organizerName: widget.organizerName,
        packName: widget.pack.name,
        eventUrl: ApiConfig.eventUrl(widget.eventId),
        sessions: _myReservedSessions,
      ).timeout(const Duration(seconds: 15));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Añadido al calendario del dispositivo'),
          ),
        );
      }
    } on CalendarAccessDeniedException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Activa el permiso de calendario en los ajustes del '
              'dispositivo para poder añadir la reserva',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo añadir al calendario del dispositivo'),
          ),
        );
      }
    }
  }

  // Same "every session over" convention used for the closed pack card.
  bool get _isPast {
    final candidateSessions = _candidateSessions;
    if (candidateSessions.isEmpty) return false;
    final now = DateTime.now();
    return candidateSessions.every((s) => s.endDatetime.isBefore(now));
  }

  // A pack has no capacity of its own - it's full once the sessions it
  // needs have none left. A fixed pack needs every session it covers, so
  // any one of them being full blocks it; a customizable pack only needs
  // whichever sessions get picked, so it's only truly full once nothing is
  // left to pick from at all.
  bool get _isFull {
    final candidateSessions = _candidateSessions;
    if (candidateSessions.isEmpty) return false;
    return _isCustomizable
        ? candidateSessions.every((s) => s.isFull)
        : candidateSessions.any((s) => s.isFull);
  }

  bool get _selectionValid {
    if (_selectedSessionIds.isEmpty) return false;
    final max = widget.pack.maxSelectableSessions;
    return max == null || _selectedSessionIds.length <= max;
  }

  String? get _currentStatus => _isSignedUp
      ? 'confirmed'
      : _isPending
      ? 'pending'
      : _isAwaitingPayment
      ? 'awaiting_payment'
      : _isWaitlisted
      ? 'waitlisted'
      : null;

  void _onSessionToggled(String sessionId, bool checked) {
    setState(() {
      if (checked) {
        _selectedSessionIds.add(sessionId);
      } else {
        _selectedSessionIds.remove(sessionId);
      }
    });
  }

  void _showError(Object e) {
    if (e is AuthException && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _toggleWaitlist() async {
    if (!_isWaitlisted && _isCustomizable && !_selectionValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.pack.maxSelectableSessions != null
                ? 'Selecciona entre 1 y ${widget.pack.maxSelectableSessions} sesiones'
                : 'Selecciona al menos una sesión',
          ),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final (status, _) = _isWaitlisted
          ? await RegistrationService.leavePackWaitlist(
              token: widget.token,
              eventId: widget.eventId,
              packId: widget.pack.id,
            )
          : await RegistrationService.joinPackWaitlist(
              token: widget.token,
              eventId: widget.eventId,
              packId: widget.pack.id,
              selectedSessionIds: _isCustomizable
                  ? _selectedSessionIds.toList()
                  : null,
            );
      if (mounted) {
        setState(() => _isWaitlisted = status == 'waitlisted');
      }
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // The money, for every non-cash method, moved outside the app (straight
  // to the organizer, or through their external platform) - cancelling here
  // never refunds it automatically, so that needs to be spelled out
  // whenever a payment has actually happened (not for a still-pending
  // request, or a spot still awaiting payment).
  bool get _showsPaymentDisclaimer =>
      _isSignedUp &&
      (widget.pack.paymentType != PaymentType.offline || widget.pack.myHasPaid);

  String get _paymentMethodNote => switch (widget.pack.paymentType) {
    PaymentType.online => 'Pago a través de la plataforma del organizador',
    PaymentType.offline => 'Pago en efectivo',
    _ => 'Pago directo al organizador',
  };

  Future<bool> _confirmCancel() async {
    final pack = widget.pack;
    final isPending = _isPending;
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 24,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isPending
                    ? '¿Retirar tu solicitud?'
                    : '¿Quieres cancelar tu reserva?',
                style: Theme.of(
                  ctx,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                '${pack.name} · ${widget.organizerName}',
                style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(ctx).colorScheme.outline,
                ),
              ),
              const SizedBox(height: 24),
              _infoRow(
                ctx,
                icon: Icons.calendar_month_outlined,
                label: 'PACK CONTRATADO',
                value: pack.name,
              ),
              if (!isPending) ...[
                const Divider(height: 32),
                _infoRow(
                  ctx,
                  icon: Icons.account_balance_wallet_outlined,
                  label: 'MÉTODO DE PAGO',
                  value: '${pack.paymentType.label} · $_paymentMethodNote',
                ),
              ],
              if (_showsPaymentDisclaimer) ...[
                const SizedBox(height: 20),
                AtryumPaymentNotice(
                  icon: Icons.info_outline,
                  title: 'Información sobre tu pago',
                  children: [
                    Text(
                      'El pago se realizó ${widget.pack.paymentType == PaymentType.online ? 'a través de la plataforma del organizador' : 'directamente a ${widget.organizerName}'} mediante ${pack.paymentType.label}. '
                      'Cancelar tu reserva no genera un reembolso automático.',
                      style: Theme.of(ctx).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Si deseas solicitar una devolución, contacta con ${widget.organizerName}.',
                      style: Theme.of(ctx).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: Theme.of(ctx).colorScheme.error,
                ),
                child: Text(
                  isPending ? 'Retirar solicitud' : 'Confirmar cancelación',
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                child: const Text('Mantener mi reserva'),
              ),
            ],
          ),
        ),
      ),
    );
    return confirmed == true;
  }

  Widget _infoRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: colorScheme.outline),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colorScheme.outline,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _toggleSignUp() async {
    if (_isCommitted) {
      if (!await _confirmCancel()) return;
      setState(() => _isLoading = true);
      try {
        final (status, _) = await RegistrationService.cancelPackSignUp(
          token: widget.token,
          eventId: widget.eventId,
          packId: widget.pack.id,
        );
        if (mounted) {
          setState(() {
            _isSignedUp = status == 'confirmed';
            _isPending = status == 'pending';
            _isAwaitingPayment = status == 'awaiting_payment';
          });
        }
      } catch (e) {
        _showError(e);
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
      return;
    }
    await _confirmSignUp();
  }

  Future<void> _confirmSignUp() async {
    if (_isCustomizable && !_selectionValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.pack.maxSelectableSessions != null
                ? 'Selecciona entre 1 y ${widget.pack.maxSelectableSessions} sesiones'
                : 'Selecciona al menos una sesión',
          ),
        ),
      );
      return;
    }

    String? phone;
    if (widget.requiresPhoneNumber || widget.termsUrl != null) {
      phone = await showReservationConfirmationSheet(
        context: context,
        requiresPhoneNumber: widget.requiresPhoneNumber,
        termsUrl: widget.termsUrl,
      );
      if (phone == null) return;
    }

    setState(() => _isLoading = true);
    try {
      final (status, _) = await RegistrationService.signUpForPack(
        token: widget.token,
        eventId: widget.eventId,
        packId: widget.pack.id,
        selectedSessionIds: _isCustomizable
            ? _selectedSessionIds.toList()
            : null,
        phone: phone,
      );
      if (mounted) {
        setState(() {
          _isSignedUp = status == 'confirmed';
          _isPending = status == 'pending';
          _isAwaitingPayment = status == 'awaiting_payment';
        });
      }
      if (status == 'confirmed') {
        _showReservationConfirmed();
      } else if (status == 'awaiting_payment') {
        await _openPayment();
      }
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openPayment() async {
    final status = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => PaymentScreen(
          token: widget.token,
          eventId: widget.eventId,
          packId: widget.pack.id,
          packName: widget.pack.name,
          paymentType: widget.pack.paymentType,
          paymentDetails: widget.pack.paymentDetails,
          bizumConcept: widget.pack.bizumConcept,
          paymentDeadline: widget.pack.myPaymentDeadline,
        ),
      ),
    );
    if (status == null || !mounted) return;
    if (status == 'cancelled') {
      setState(() {
        _isSignedUp = false;
        _isWaitlisted = false;
        _isPending = false;
        _isAwaitingPayment = false;
      });
      return;
    }
    // The capacity hold might lose a last-moment race to someone else
    // finishing their own hold first - the backend re-checks and waitlists
    // this student instead of confirming in that case.
    setState(() {
      _isSignedUp = status == 'confirmed';
      _isWaitlisted = status == 'waitlisted';
      _isPending = false;
      _isAwaitingPayment = false;
    });
    if (status == 'confirmed') {
      _showReservationConfirmed();
    } else if (status == 'waitlisted') {
      _showWaitlistedAfterPayment();
    }
  }

  void _showReservationConfirmed() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reserva confirmada'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.pack.name}\n${widget.pack.price.toStringAsFixed(2)} ${widget.pack.currency}',
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _addToCalendar,
              icon: const Icon(Icons.calendar_month_outlined),
              label: const Text('Añadir al calendario'),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  void _showWaitlistedAfterPayment() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('El aforo se completó'),
        content: const Text(
          'El aforo se completó justo antes de poder confirmar tu plaza. '
          'Te hemos puesto en la lista de espera y te avisaremos si se '
          'libera un hueco. Como ya has pagado, contacta con el '
          'organizador del evento para resolverlo - ATRYUM no gestiona '
          'los pagos.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionTile(Session s) {
    final start = s.startDatetime;
    final end = s.endDatetime;
    final showCheckbox = _isCustomizable && !_isCommitted;
    final selected = _selectedSessionIds.contains(s.id);
    final showCheckmark = _isCustomizable && _isCommitted && selected;

    return AtryumCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: showCheckbox
            ? Checkbox(
                value: selected,
                onChanged: (v) => _onSessionToggled(s.id, v ?? false),
              )
            : showCheckmark
            ? Icon(
                Icons.check_circle,
                color: Theme.of(context).colorScheme.primary,
              )
            : null,
        title: Text(
          s.name,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              '${formatSessionDate(start)} · ${formatSessionTime(start)} – ${formatSessionTime(end)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (s.address != null && s.address!.isNotEmpty)
              Text(s.address!, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        onTap: showCheckbox ? () => _onSessionToggled(s.id, !selected) : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pack = widget.pack;
    final colorScheme = Theme.of(context).colorScheme;
    final candidateSessions = pack.sessionIds
        .map((id) => widget.sessions.where((s) => s.id == id).firstOrNull)
        .whereType<Session>()
        .toList();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) Navigator.of(context).pop(_currentStatus);
      },
      child: AtryumScaffold(
        appBar: AppBar(title: Text(pack.name)),
        body: AbsorbPointer(
          absorbing: _isLoading,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  Icon(Icons.payments_outlined, color: colorScheme.primary),
                  const SizedBox(width: 10),
                  Text(
                    '${pack.price.toStringAsFixed(2)} ${pack.currency}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(_packPaymentIcon(pack.paymentType), size: 16),
                  const SizedBox(width: 10),
                  Text(
                    pack.paymentType.label,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
              if (pack.description != null && pack.description!.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  pack.description!,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              if (_isSignedUp) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _addToCalendar,
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: const Text('Añadir al calendario'),
                ),
              ],
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 16),
              if (_isCustomizable && !_isCommitted)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    pack.maxSelectableSessions != null
                        ? 'Elige hasta ${pack.maxSelectableSessions} sesiones'
                        : 'Elige tus sesiones',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              SessionsSection(
                title: 'Sesiones incluidas',
                items: candidateSessions,
                startOf: (s) => s.startDatetime,
                cardBuilder: _buildSessionTile,
              ),
              const SizedBox(height: 90),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isPast) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.event_busy_outlined,
                        color: colorScheme.outline,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _isCommitted
                              ? 'Este evento ya ha finalizado. Tu reserva se '
                                    'mantiene en tu historial, pero ya no se '
                                    'puede modificar ni cancelar.'
                              : 'Este evento ya ha finalizado, así que ya no '
                                    'es posible reservar una plaza.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: colorScheme.outline),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ] else if (_isFull &&
                  !_isSignedUp &&
                  !_isPending &&
                  !_isAwaitingPayment) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.groups_outlined, color: colorScheme.error),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _isWaitlisted
                              ? 'Esta clase ha alcanzado el aforo máximo. Te '
                                    'avisaremos en cuanto se libere una plaza.'
                              : 'Esta clase ha alcanzado el aforo máximo. '
                                    'Puedes avisarte para saber si se libera '
                                    'una plaza.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: colorScheme.onErrorContainer),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ] else if (_isPending) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.hourglass_top, color: colorScheme.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Tu solicitud está pendiente de aprobación por '
                          'parte del profesor. Si la acepta, te '
                          'notificaremos para que puedas continuar con la '
                          'reserva. Si la rechaza, también te informaremos.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: colorScheme.onPrimaryContainer),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ] else if (!_isCommitted) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'El precio lo fija el organizador y el pago se realiza '
                    'directamente con él. ATRYUM no recibe ni gestiona el '
                    'dinero. Si tienes alguna duda sobre el pago o necesitas '
                    'solicitar una devolución, contacta con el organizador.',
                    textAlign: TextAlign.center,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: colorScheme.outline),
                  ),
                ),
              ],
              SizedBox(
                width: double.infinity,
                height: 48,
                child: SignupActionButton(
                  isFull: _isFull,
                  isSignedUp: _isSignedUp,
                  isWaitlisted: _isWaitlisted,
                  isPending: _isPending,
                  isAwaitingPayment: _isAwaitingPayment,
                  isPast: _isPast,
                  isLoading: _isLoading,
                  defaultLabel: pack.paymentType == PaymentType.offline
                      ? 'Reservar'
                      : 'Reservar y pagar',
                  payIcon: _packPaymentIcon(pack.paymentType),
                  payTooltip: _packPaymentTooltip(pack.paymentType),
                  onPay: pack.paymentType == PaymentType.offline
                      ? null
                      : _openPayment,
                  onToggleSignUp: _toggleSignUp,
                  onToggleWaitlist: _toggleWaitlist,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
