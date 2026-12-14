import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../models/pack.dart';
import '../models/registrant.dart';
import '../models/session.dart';
import '../services/auth_service.dart';
import '../services/registration_service.dart';
import '../utils/session_format.dart';
import '../widgets/image_viewer_dialog.dart';
import 'public_profile_screen.dart';

enum RegistrantsTargetType { session, pack }

class RegistrantsScreen extends StatefulWidget {
  final String token;
  final String currentUserId;
  final String eventId;
  final RegistrantsTargetType targetType;
  final String targetId;
  final String targetName;
  final List<Session> sessions;
  final PaymentType? paymentType;
  final DateTime? sessionStart;
  final DateTime? sessionEnd;

  const RegistrantsScreen({
    super.key,
    required this.token,
    required this.currentUserId,
    required this.eventId,
    required this.targetType,
    required this.targetId,
    required this.targetName,
    this.sessions = const [],
    this.paymentType,
    this.sessionStart,
    this.sessionEnd,
  });

  @override
  State<RegistrantsScreen> createState() => _RegistrantsScreenState();
}

class _RegistrantsScreenState extends State<RegistrantsScreen> {
  List<Registrant>? _registrants;
  bool _loading = true;
  String? _error;
  final Set<String> _respondingUserIds = {};
  final Set<String> _expandedUserIds = {};

  void _toggleExpanded(String userId) {
    setState(() {
      if (!_expandedUserIds.remove(userId)) _expandedUserIds.add(userId);
    });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final registrants = widget.targetType == RegistrantsTargetType.session
          ? await RegistrationService.getSessionRegistrants(
              token: widget.token,
              eventId: widget.eventId,
              sessionId: widget.targetId,
            )
          : await RegistrationService.getPackRegistrants(
              token: widget.token,
              eventId: widget.eventId,
              packId: widget.targetId,
            );
      if (mounted) setState(() => _registrants = registrants);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'No se pudo cargar la lista');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Color _statusColor(RegistrationStatus status) => switch (status) {
    RegistrationStatus.confirmed => Colors.green.shade700,
    RegistrationStatus.pending => Colors.grey.shade600,
    RegistrationStatus.waitlisted => Colors.amber.shade800,
    RegistrationStatus.awaitingPayment => Colors.orange.shade800,
  };

  bool get _showsPayment =>
      widget.targetType == RegistrantsTargetType.pack &&
      widget.paymentType != null;

  // The organizer can always override the payment status by hand, whatever
  // the payment method - e.g. a student paid but the proof never got
  // uploaded, or a Bizum/transfer confirmation needs correcting.
  bool get _canTogglePayment => widget.paymentType != null;

  // While taking attendance for a session, a registrant who got in through
  // a pack can also be marked as paid right here, instead of making the
  // organizer leave and find them again in that pack's own registrants
  // screen.
  bool _canToggleRegistrantPayment(Registrant r) {
    if (widget.targetType == RegistrantsTargetType.pack) {
      return _canTogglePayment;
    }
    return r.viaPackId != null && r.viaPackPaymentType != null;
  }

  Future<void> _togglePaid(Registrant r, {required String packId}) async {
    final newValue = !r.hasPaid;
    try {
      await RegistrationService.setPackPaymentStatus(
        token: widget.token,
        eventId: widget.eventId,
        packId: packId,
        userId: r.userId,
        hasPaid: newValue,
      );
      if (mounted) {
        setState(() {
          final index = _registrants!.indexWhere((x) => x.userId == r.userId);
          _registrants![index] = r.copyWith(hasPaid: newValue);
        });
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Ocurrió un error')));
      }
    }
  }

  Future<void> _rejectPaymentProof(Registrant r, {required String packId}) async {
    try {
      await RegistrationService.rejectPaymentProof(
        token: widget.token,
        eventId: widget.eventId,
        packId: packId,
        userId: r.userId,
      );
      if (mounted) await _load();
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Ocurrió un error')));
      }
    }
  }

  // When attendance and payment controls end up side by side (a pack
  // registrant shown from the session view), group them under one shared
  // label with a divider between the two clusters of icons, so it reads as
  // "these two things are different" without implying two separate titles.
  Widget _attendanceAndPaymentGroup(
    List<Widget> attendanceButtons,
    List<Widget> paymentButtons,
  ) => Column(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Text(
        'Asistencia y pago',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.outline,
        ),
      ),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ...attendanceButtons,
          const VerticalDivider(
            width: 20,
            thickness: 1,
            indent: 6,
            endIndent: 6,
          ),
          ...paymentButtons,
        ],
      ),
    ],
  );

  bool get _showsAttendance =>
      widget.targetType == RegistrantsTargetType.session;

  Future<void> _setAttendance(Registrant r, bool attended) async {
    if (r.attended == attended) return;
    try {
      await RegistrationService.markSessionAttendance(
        token: widget.token,
        eventId: widget.eventId,
        sessionId: widget.targetId,
        userId: r.userId,
        attended: attended,
      );
      if (mounted) {
        setState(() {
          final index = _registrants!.indexWhere((x) => x.userId == r.userId);
          _registrants![index] = r.copyWith(attended: attended);
        });
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Ocurrió un error')));
      }
    }
  }

  Future<void> _respondToRequest(Registrant r, bool approve) async {
    setState(() => _respondingUserIds.add(r.userId));
    try {
      approve
          ? await RegistrationService.approvePackRequest(
              token: widget.token,
              eventId: widget.eventId,
              packId: widget.targetId,
              userId: r.userId,
            )
          : await RegistrationService.rejectPackRequest(
              token: widget.token,
              eventId: widget.eventId,
              packId: widget.targetId,
              userId: r.userId,
            );
      if (mounted) await _load();
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Ocurrió un error')));
      }
    } finally {
      if (mounted) {
        setState(() => _respondingUserIds.remove(r.userId));
      }
    }
  }

  Future<void> _confirmRevoke(Registrant r) async {
    final name = r.displayName.isNotEmpty ? r.displayName : r.username;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Revocar inscripción?'),
        content: Text('$name perderá su plaza en "${widget.targetName}".'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            child: const Text('Revocar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await RegistrationService.revokePackRegistration(
        token: widget.token,
        eventId: widget.eventId,
        packId: widget.targetId,
        userId: r.userId,
      );
      if (mounted) {
        setState(() => _registrants!.removeWhere((x) => x.userId == r.userId));
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Ocurrió un error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessionStart = widget.sessionStart;
    return Scaffold(
      appBar: AppBar(
        title: sessionStart != null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(widget.targetName),
                  Text(
                    widget.sessionEnd != null
                        ? '${formatSessionDate(sessionStart)} · ${formatSessionTime(sessionStart)} – ${formatSessionTime(widget.sessionEnd!)}'
                        : '${formatSessionDate(sessionStart)} · ${formatSessionTime(sessionStart)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                ],
              )
            : Text(widget.targetName),
      ),
      body: Builder(
        builder: (context) {
          if (_loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_error != null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: _load,
                      child: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            );
          }
          final registrants = _registrants ?? [];
          if (registrants.isEmpty) {
            return Center(
              child: Text(
                'Todavía no hay nadie inscrito',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
            );
          }
          return ListView.separated(
            itemCount: registrants.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final r = registrants[index];
              final isSession =
                  widget.targetType == RegistrantsTargetType.session;
              final attendanceButtons =
                  _showsAttendance && r.status == RegistrationStatus.confirmed
                  ? [
                      IconButton(
                        icon: const Icon(Icons.check_circle),
                        color: r.attended
                            ? Colors.green.shade700
                            : Colors.grey.shade400,
                        tooltip: 'Asistido',
                        onPressed: () => _setAttendance(r, true),
                      ),
                      IconButton(
                        icon: const Icon(Icons.cancel),
                        color: !r.attended
                            ? Colors.red.shade700
                            : Colors.grey.shade400,
                        tooltip: 'No asistido',
                        onPressed: () => _setAttendance(r, false),
                      ),
                    ]
                  : null;
              final paymentButtons = <Widget>[
                if (_showsPayment && r.paymentProofUrl != null) ...[
                  IconButton(
                    icon: const Icon(Icons.receipt_long_outlined),
                    tooltip: 'Ver comprobante',
                    onPressed: () => showImageViewer(context, [
                      ApiConfig.mediaUrl(r.paymentProofUrl!),
                    ]),
                  ),
                  IconButton(
                    icon: const Icon(Icons.block_outlined),
                    color: Colors.red.shade700,
                    tooltip: 'Rechazar comprobante',
                    onPressed: () =>
                        _rejectPaymentProof(r, packId: widget.targetId),
                  ),
                ],
                if (_canToggleRegistrantPayment(r))
                  IconButton(
                    icon: Icon(r.hasPaid ? Icons.paid : Icons.money_off),
                    color: r.hasPaid
                        ? Colors.green.shade700
                        : Colors.red.shade700,
                    tooltip: r.hasPaid
                        ? 'Marcar como no pagado'
                        : 'Marcar como pagado',
                    onPressed: () => _togglePaid(
                      r,
                      packId: widget.targetType == RegistrantsTargetType.pack
                          ? widget.targetId
                          : r.viaPackId!,
                    ),
                  )
                else if (_showsPayment)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Tooltip(
                      message: r.hasPaid ? 'Pagado' : 'No pagado',
                      child: Icon(
                        r.hasPaid ? Icons.paid : Icons.money_off,
                        color: r.hasPaid
                            ? Colors.green.shade700
                            : Colors.red.shade700,
                      ),
                    ),
                  ),
              ];
              final isExpanded = _expandedUserIds.contains(r.userId);
              final displayName = r.displayName.isNotEmpty
                  ? r.displayName
                  : r.username;
              final sessionNames = r.selectedSessionIds
                  .map(
                    (id) => widget.sessions
                        .where((s) => s.id == id)
                        .firstOrNull
                        ?.name,
                  )
                  .whereType<String>()
                  .toList();
              return ListTile(
                leading: CircleAvatar(
                  backgroundImage: r.profileImage != null
                      ? NetworkImage(ApiConfig.mediaUrl(r.profileImage!))
                      : null,
                  child: r.profileImage == null
                      ? const Icon(Icons.person_outline)
                      : null,
                ),
                title: isSession
                    ? Row(
                        children: [
                          Expanded(child: Text(displayName)),
                          IconButton(
                            icon: Icon(
                              isExpanded
                                  ? Icons.expand_less
                                  : Icons.expand_more,
                            ),
                            tooltip: isExpanded
                                ? 'Ocultar info'
                                : 'Ver pago y confirmación',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () => _toggleExpanded(r.userId),
                          ),
                        ],
                      )
                    : Text(displayName),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [
                        '@${r.username}',
                        if (r.phone != null && r.phone!.isNotEmpty) r.phone!,
                        if (sessionNames.isNotEmpty) sessionNames.join(', '),
                        if (r.viaPack != null) 'vía pack "${r.viaPack}"',
                      ].join(' · '),
                    ),
                    if (isSession && isExpanded) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: _statusColor(
                                r.status,
                              ).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: _statusColor(r.status)),
                            ),
                            child: Text(
                              r.status.label,
                              style: TextStyle(
                                color: _statusColor(r.status),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (r.viaPack != null)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  r.hasPaid ? Icons.paid : Icons.money_off,
                                  size: 16,
                                  color: r.hasPaid
                                      ? Colors.green.shade700
                                      : Colors.red.shade700,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  r.hasPaid ? 'Pagado' : 'No pagado',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          if (r.paymentProofUrl != null)
                            InkWell(
                              onTap: () => showImageViewer(context, [
                                ApiConfig.mediaUrl(r.paymentProofUrl!),
                              ]),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.receipt_long_outlined,
                                    size: 16,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Ver comprobante',
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.primary,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.targetType == RegistrantsTargetType.pack &&
                        r.status == RegistrationStatus.pending) ...[
                      if (_respondingUserIds.contains(r.userId))
                        const Padding(
                          padding: EdgeInsets.all(8),
                          child: SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else ...[
                        IconButton(
                          icon: const Icon(Icons.check_circle_outline),
                          color: Colors.green.shade700,
                          tooltip: 'Aprobar solicitud',
                          onPressed: () => _respondToRequest(r, true),
                        ),
                        IconButton(
                          icon: const Icon(Icons.cancel_outlined),
                          color: Colors.red.shade700,
                          tooltip: 'Rechazar solicitud',
                          onPressed: () => _respondToRequest(r, false),
                        ),
                      ],
                    ],
                    if (attendanceButtons != null && paymentButtons.isNotEmpty)
                      _attendanceAndPaymentGroup(
                        attendanceButtons,
                        paymentButtons,
                      )
                    else ...[
                      ...?attendanceButtons,
                      ...paymentButtons,
                    ],
                    if (widget.targetType == RegistrantsTargetType.pack &&
                        r.status == RegistrationStatus.confirmed)
                      IconButton(
                        icon: const Icon(Icons.person_remove_outlined),
                        color: Theme.of(context).colorScheme.error,
                        tooltip: 'Revocar inscripción',
                        onPressed: () => _confirmRevoke(r),
                      ),
                    if (!isSession && r.status != RegistrationStatus.pending)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _statusColor(r.status).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: _statusColor(r.status)),
                        ),
                        child: Text(
                          r.status.label,
                          style: TextStyle(
                            color: _statusColor(r.status),
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PublicProfileScreen(
                      token: widget.token,
                      userId: r.userId,
                      currentUserId: widget.currentUserId,
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
