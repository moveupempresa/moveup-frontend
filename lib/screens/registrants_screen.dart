import 'package:flutter/material.dart';
import '../widgets/atryum_controls.dart';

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
  // Only set (and only meaningful) for pack targets - decides whether a
  // separate "Pendiente de aprobación" group is shown.
  final ApprovalMode? approvalMode;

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
    this.approvalMode,
  });

  @override
  State<RegistrantsScreen> createState() => _RegistrantsScreenState();
}

class _RegistrantsScreenState extends State<RegistrantsScreen> {
  List<Registrant>? _registrants;
  bool _loading = true;
  String? _error;
  final Set<String> _respondingUserIds = {};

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
    // Someone on the waitlist doesn't have a confirmed spot yet, so there's
    // nothing to mark as paid or not - that only becomes relevant once they
    // move into an actual reservation.
    if (r.status == RegistrationStatus.waitlisted) return false;
    // Still awaiting the organizer's approval - there's no confirmed spot
    // to mark as paid or not yet, same reasoning as for the waitlist above.
    if (r.status == RegistrationStatus.pending) return false;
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

  Future<void> _rejectPaymentProof(
    Registrant r, {
    required String packId,
  }) async {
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

  // Session registrants are shown as a table (see _buildColumnHeader) with
  // "Asistencia" and "Pago" as fixed-width columns - these widths are shared
  // between the header and every row so the icons line up underneath it.
  static const double _attendanceColumnWidth = 96;
  static const double _dividerColumnWidth = 24;
  static const double _paymentColumnWidth = 48;

  Widget _buildColumnHeader(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          Expanded(child: Text('Alumno', style: style)),
          SizedBox(
            width: _attendanceColumnWidth,
            child: Text(
              'Asistencia',
              textAlign: TextAlign.center,
              style: style,
            ),
          ),
          const SizedBox(width: _dividerColumnWidth),
          SizedBox(
            width: _paymentColumnWidth,
            child: Text('Pago', textAlign: TextAlign.center, style: style),
          ),
        ],
      ),
    );
  }

  // Labels the "Reservas activas"/"Lista de espera" split in the registrant
  // list - only shown at all when there's a waitlist to separate from (see
  // where it's used in build()).
  Widget _buildGroupHeader(BuildContext context, String label) {
    return Container(
      width: double.infinity,
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }

  Widget _buildSessionColumns(
    List<Widget>? attendanceButtons,
    Widget? paymentButton,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: _attendanceColumnWidth,
          child: attendanceButtons != null
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: attendanceButtons,
                )
              : const SizedBox.shrink(),
        ),
        SizedBox(
          width: _dividerColumnWidth,
          child: Center(
            child: SizedBox(
              height: 32,
              child: VerticalDivider(
                width: 1,
                thickness: 1,
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
          ),
        ),
        SizedBox(
          width: _paymentColumnWidth,
          child: paymentButton ?? const SizedBox.shrink(),
        ),
      ],
    );
  }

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

  void _showIconLegend() {
    final isSession = widget.targetType == RegistrantsTargetType.session;
    final entries = <(IconData, Color?, String, String)>[
      if (isSession) ...[
        (
          Icons.check_circle,
          Colors.green.shade700,
          'Asistió',
          'Marca al alumno como asistente a esta sesión.',
        ),
        (
          Icons.cancel,
          Colors.red.shade700,
          'No asistió',
          'Marca al alumno como no asistente a esta sesión.',
        ),
        (
          Icons.paid,
          Colors.green.shade700,
          'Pagado',
          'Solo aparece si se apuntó vía un pack de pago. Alterna entre pagado y no pagado.',
        ),
      ] else ...[
        (
          Icons.receipt_long_outlined,
          null,
          'Ver comprobante',
          'Abre la captura de pago que subió el alumno.',
        ),
        (
          Icons.cancel_outlined,
          Colors.red.shade700,
          'Rechazar comprobante',
          'Borra esa captura y le da al alumno un plazo para subir una válida antes de perder su plaza. No lo elimina del evento.',
        ),
        (
          Icons.paid,
          Colors.green.shade700,
          'Pagado',
          'Alterna entre pagado y no pagado a mano.',
        ),
        (
          Icons.check_circle_outline,
          Colors.green.shade700,
          'Aprobar solicitud',
          'Solo para packs que requieren aprobación manual: acepta la solicitud de inscripción.',
        ),
        (
          Icons.cancel_outlined,
          Colors.red.shade700,
          'Rechazar solicitud',
          'Solo para packs que requieren aprobación manual: rechaza la solicitud de inscripción.',
        ),
        (
          Icons.person_remove_outlined,
          Theme.of(context).colorScheme.error,
          'Revocar inscripción',
          'Elimina al alumno del evento de inmediato, sin plazo ni posibilidad de reenviar nada.',
        ),
      ],
    ];

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Qué hace cada icono?'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: entries.length,
            separatorBuilder: (_, __) => const Divider(height: 24),
            itemBuilder: (_, i) {
              final (icon, color, title, description) = entries[i];
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, color: color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          description,
                          style: Theme.of(ctx).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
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
    final typeLabel = widget.targetType == RegistrantsTargetType.pack
        ? 'Pack'
        : 'Sesión';
    return AtryumScaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              typeLabel,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.normal,
              ),
            ),
            Text(widget.targetName),
            if (sessionStart != null)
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
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: '¿Qué hace cada icono?',
            onPressed: _showIconLegend,
          ),
        ],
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
          final isSessionView =
              widget.targetType == RegistrantsTargetType.session;
          // A session never produces a 'pending' registration directly - it
          // only shows up here via a pack with manual approval, so the
          // session side of this is purely informational (no approve/reject
          // controls, just the grouping and each row's status chip).
          final showPendingGroup =
              isSessionView || widget.approvalMode == ApprovalMode.manual;
          final activeRegistrants = registrants
              .where(
                (r) =>
                    r.status != RegistrationStatus.waitlisted &&
                    !(showPendingGroup &&
                        r.status == RegistrationStatus.pending),
              )
              .toList();
          final pendingRegistrants = showPendingGroup
              ? registrants
                    .where((r) => r.status == RegistrationStatus.pending)
                    .toList()
              : const <Registrant>[];
          final waitlistedRegistrants = registrants
              .where((r) => r.status == RegistrationStatus.waitlisted)
              .toList();
          final hasPendingGroup = pendingRegistrants.isNotEmpty;
          final hasWaitlist = waitlistedRegistrants.isNotEmpty;
          final hasGroups = hasPendingGroup || hasWaitlist;
          final orderedRegistrants = [
            ...activeRegistrants,
            ...pendingRegistrants,
            ...waitlistedRegistrants,
          ];

          Widget buildItem(BuildContext context, int index) {
            final r = orderedRegistrants[index];
            final isSession =
                widget.targetType == RegistrantsTargetType.session;
            final sessionAttendanceButtons =
                _showsAttendance && r.status == RegistrationStatus.confirmed
                ? [
                    IconButton(
                      icon: Icon(
                        Icons.check_circle,
                        color: r.attended
                            ? Colors.green.shade700
                            : Colors.grey.shade400,
                      ),
                      tooltip: 'Asistido',
                      onPressed: () => _setAttendance(r, true),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.cancel,
                        color: !r.attended
                            ? Colors.red.shade700
                            : Colors.grey.shade400,
                      ),
                      tooltip: 'No asistido',
                      onPressed: () => _setAttendance(r, false),
                    ),
                  ]
                : null;
            final sessionPaymentButton =
                isSession && _canToggleRegistrantPayment(r)
                ? IconButton(
                    icon: Icon(
                      r.hasPaid ? Icons.paid : Icons.money_off,
                      color: r.hasPaid
                          ? Colors.green.shade700
                          : Colors.red.shade700,
                    ),
                    tooltip: r.hasPaid
                        ? 'Marcar como no pagado'
                        : 'Marcar como pagado',
                    onPressed: () => _togglePaid(r, packId: r.viaPackId!),
                  )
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
                  icon: const Icon(Icons.cancel_outlined),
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
              else if (_showsPayment &&
                  r.status != RegistrationStatus.waitlisted &&
                  r.status != RegistrationStatus.pending)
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
            final avatar = CircleAvatar(
              backgroundImage: r.profileImage != null
                  ? NetworkImage(ApiConfig.mediaUrl(r.profileImage!))
                  : null,
              child: r.profileImage == null
                  ? const Icon(Icons.person_outline)
                  : null,
            );
            final subtitleLine = [
              '@${r.username}',
              if (r.phone != null && r.phone!.isNotEmpty) r.phone!,
              if (sessionNames.isNotEmpty) sessionNames.join(', '),
              if (r.viaPack != null) 'vía pack "${r.viaPack}"',
            ].join(' · ');
            void openProfile() => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PublicProfileScreen(
                  token: widget.token,
                  userId: r.userId,
                  currentUserId: widget.currentUserId,
                ),
              ),
            );

            if (isSession) {
              return ListTile(
                leading: avatar,
                title: Text(displayName),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(subtitleLine),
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
                        if (r.viaPack != null &&
                            r.status != RegistrationStatus.waitlisted &&
                            r.status != RegistrationStatus.pending)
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
                                  color: Theme.of(context).colorScheme.primary,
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
                ),
                trailing: _buildSessionColumns(
                  sessionAttendanceButtons,
                  sessionPaymentButton,
                ),
                onTap: openProfile,
              );
            }

            // Pack view: the action icons (payment/revoke/status chip) can
            // add up to more width than a narrow phone has left once the
            // avatar is in, squeezing the name/username down to almost
            // nothing and forcing it to wrap mid-word. Giving them their
            // own row below instead means the name always gets (close to)
            // the full row width to wrap on normally.
            return InkWell(
              onTap: openProfile,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        avatar,
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayName,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                subtitleLine,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        if (r.status == RegistrationStatus.pending) ...[
                          if (_respondingUserIds.contains(r.userId))
                            const Padding(
                              padding: EdgeInsets.all(8),
                              child: SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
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
                        ...paymentButtons,
                        if (r.status == RegistrationStatus.confirmed)
                          IconButton(
                            icon: const Icon(Icons.person_remove_outlined),
                            color: Theme.of(context).colorScheme.error,
                            tooltip: 'Revocar inscripción',
                            onPressed: () => _confirmRevoke(r),
                          ),
                        if (r.status != RegistrationStatus.pending)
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
                      ],
                    ),
                  ],
                ),
              ),
            );
          }

          final pendingGroupStart = activeRegistrants.length;
          final waitlistGroupStart =
              activeRegistrants.length + pendingRegistrants.length;
          final children = <Widget>[
            if (hasGroups && activeRegistrants.isNotEmpty)
              _buildGroupHeader(
                context,
                'Reservas activas (${activeRegistrants.length})',
              ),
            for (var i = 0; i < orderedRegistrants.length; i++) ...[
              if (i > 0 && i != pendingGroupStart && i != waitlistGroupStart)
                const Divider(height: 1),
              if (hasPendingGroup && i == pendingGroupStart)
                _buildGroupHeader(
                  context,
                  'Pendiente de aprobación (${pendingRegistrants.length})',
                ),
              if (hasWaitlist && i == waitlistGroupStart)
                _buildGroupHeader(
                  context,
                  'Lista de espera (${waitlistedRegistrants.length})',
                ),
              buildItem(context, i),
            ],
          ];
          final list = ListView(children: children);
          if (!isSessionView) return list;
          return Column(
            children: [
              _buildColumnHeader(context),
              const Divider(height: 1),
              Expanded(child: list),
            ],
          );
        },
      ),
    );
  }
}
