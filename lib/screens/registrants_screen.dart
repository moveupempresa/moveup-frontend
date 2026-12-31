import 'package:flutter/material.dart';
import '../constants/atryum_style.dart';
import '../constants/atryum_typography.dart';
import '../widgets/atryum_controls.dart';

import '../config/api_config.dart';
import '../models/pack.dart';
import '../models/registrant.dart';
import '../models/session.dart';
import '../services/auth_service.dart';
import '../services/registration_service.dart';
import '../utils/session_format.dart';
import '../widgets/image_viewer_dialog.dart';
import '../widgets/reservation_request_buttons.dart';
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

  static const _attendanceWidth = 96.0;
  static const _paymentWidth = 52.0;

  bool get _isSession => widget.targetType == RegistrantsTargetType.session;

  Color get _paidColor => Theme.of(context).brightness == Brightness.dark
      ? Colors.green.shade300
      : Colors.green.shade700;

  Widget _columns(Widget person, {Widget? attendance, Widget? payment}) {
    final theme = Theme.of(context);
    final divider = theme.colorScheme.onSurface.withValues(alpha: .22);
    return Stack(
      children: [
        if (_isSession)
          Positioned(
            top: 0,
            bottom: 0,
            right: _paymentWidth,
            width: 1,
            child: ColoredBox(color: divider),
          ),
        Row(
          children: [
            Expanded(child: person),
            if (_isSession)
              SizedBox(
                width: _attendanceWidth,
                child: Center(child: attendance),
              ),
            SizedBox(
              width: _paymentWidth,
              child: Center(child: payment),
            ),
          ],
        ),
      ],
    );
  }

  Widget _columnHeader(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall;
    return _columns(
      Padding(
        padding: const EdgeInsets.only(left: 10, bottom: 5, top: 5),
        child: Text('Alumno', style: style),
      ),
      attendance: Text('Asistencia', style: style, textAlign: TextAlign.center),
      payment: Text('Pago', style: style, textAlign: TextAlign.center),
    );
  }

  Widget _attendanceButton(Registrant r, bool attended) {
    final color = attended ? AtryumStyle.blue : AtryumStyle.ember;
    final selected = r.attended == attended;
    return Semantics(
      selected: selected,
      child: IconButton(
        iconSize: 17,
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
        tooltip: attended ? 'Asistió' : 'No asistió',
        onPressed: () => _setAttendance(r, attended),
        icon: DecoratedBox(
          decoration: BoxDecoration(
            color: selected ? color : Colors.transparent,
            border: Border.all(color: color),
            borderRadius: BorderRadius.circular(7),
          ),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Icon(
              attended ? Icons.check : Icons.close,
              color: selected ? Colors.white : color,
            ),
          ),
        ),
      ),
    );
  }

  Widget? _paymentControl(Registrant r) {
    if (r.status == RegistrationStatus.pending ||
        r.status == RegistrationStatus.waitlisted) {
      return null;
    }
    final editable = _canToggleRegistrantPayment(r);
    if (!editable && !(_isSession ? r.viaPack != null : _showsPayment)) {
      return null;
    }
    final icon = Icon(
      r.hasPaid ? Icons.paid : Icons.money_off,
      size: 20,
      color: r.hasPaid ? _paidColor : AtryumStyle.ember,
    );
    if (!editable) {
      return Tooltip(message: r.hasPaid ? 'Pagado' : 'No pagado', child: icon);
    }
    return IconButton(
      icon: icon,
      tooltip: r.hasPaid ? 'Marcar como no pagado' : 'Marcar como pagado',
      onPressed: () =>
          _togglePaid(r, packId: _isSession ? r.viaPackId! : widget.targetId),
    );
  }

  Widget _registrantRow(
    BuildContext context,
    Registrant r, {
    required bool columns,
  }) {
    final theme = Theme.of(context);
    final name = r.displayName.isNotEmpty ? r.displayName : r.username;
    final details = [
      '@${r.username}',
      if (r.phone != null && r.phone!.isNotEmpty) r.phone!,
      ...r.selectedSessionIds
          .map(
            (id) => widget.sessions.where((s) => s.id == id).firstOrNull?.name,
          )
          .whereType<String>(),
      if (r.viaPack != null) 'Vía pack ${r.viaPack}',
    ];
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final isConfirmed = r.status == RegistrationStatus.confirmed;
    final hasProof = r.paymentProofUrl != null && (_isSession || _showsPayment);
    final person = Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 15,
            backgroundImage: r.profileImage != null
                ? NetworkImage(ApiConfig.mediaUrl(r.profileImage!))
                : null,
            child: r.profileImage == null
                ? const Icon(Icons.person_outline, size: 17)
                : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        style: theme.textTheme.titleSmall?.forScreen(
                          context,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (!_isSession && isConfirmed)
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 44,
                          height: 44,
                        ),
                        icon: const Icon(
                          Icons.person_remove_outlined,
                          size: 17,
                        ),
                        color: AtryumStyle.ember,
                        tooltip: 'Revocar inscripción',
                        onPressed: () => _confirmRevoke(r),
                      ),
                  ],
                ),
                for (final detail in details) Text(detail, style: secondary),
                Text(
                  r.status.label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: r.status == RegistrationStatus.waitlisted
                        ? _waitlistColor(theme)
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (hasProof)
                  TextButton(
                    style: TextButton.styleFrom(
                      alignment: Alignment.centerLeft,
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: () => showImageViewer(context, [
                      ApiConfig.mediaUrl(r.paymentProofUrl!),
                    ]),
                    child: const Text('Ver comprobante'),
                  ),
                if (!_isSession && r.status == RegistrationStatus.pending)
                  if (_respondingUserIds.contains(r.userId))
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else
                    ReservationRequestButtons(
                      onAccept: () => _respondToRequest(r, true),
                      onReject: () => _respondToRequest(r, false),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PublicProfileScreen(
            token: widget.token,
            userId: r.userId,
            currentUserId: widget.currentUserId,
          ),
        ),
      ),
      child: columns
          ? _columns(
              person,
              attendance: _isSession && isConfirmed
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _attendanceButton(r, true),
                        _attendanceButton(r, false),
                      ],
                    )
                  : null,
              payment: _paymentControl(r),
            )
          : person,
    );
  }

  Color _waitlistColor(ThemeData theme) => theme.brightness == Brightness.dark
      ? Colors.orange.shade300
      : Colors.orange.shade900;

  Widget _group(
    BuildContext context,
    String title,
    List<Registrant> items, {
    bool columns = false,
  }) {
    final theme = Theme.of(context);
    final border = theme.colorScheme.outlineVariant;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      sliver: DecoratedSliver(
        decoration: BoxDecoration(
          color: AtryumStyle(context).panel,
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(15),
        ),
        sliver: SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 5),
                child: Semantics(
                  label: '$title (${items.length})',
                  excludeSemantics: true,
                  child: Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.headlineSmall?.forScreen(
                          context,
                          weight: FontWeight.w700,
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: AtryumStyle.blue.withValues(alpha: .13),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          child: Text(
                            '${items.length}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.brightness == Brightness.dark
                                  ? AtryumStyle.rim
                                  : AtryumStyle.blue,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (columns) SliverToBoxAdapter(child: _columnHeader(context)),
            SliverList.builder(
              itemCount: items.length,
              itemBuilder: (context, index) => DecoratedBox(
                decoration: BoxDecoration(
                  border: index == 0
                      ? null
                      : Border(top: BorderSide(color: border)),
                ),
                child: _registrantRow(context, items[index], columns: columns),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 4)),
          ],
        ),
      ),
    );
  }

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
    final entries = <(IconData?, Color?, String, String)>[
      if (isSession) ...[
        (
          Icons.check,
          AtryumStyle.blue,
          'Asistió',
          'Marca al alumno como asistente a esta sesión.',
        ),
        (
          Icons.close,
          AtryumStyle.ember,
          'No asistió',
          'Marca al alumno como no asistente a esta sesión.',
        ),
        (
          Icons.paid,
          _paidColor,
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
          Icons.paid,
          _paidColor,
          'Pagado',
          'Alterna entre pagado y no pagado a mano.',
        ),
        (
          null,
          null,
          'Aceptar',
          'Solo para packs que requieren aprobación manual: acepta la solicitud de inscripción.',
        ),
        (
          null,
          null,
          'Rechazar',
          'Solo para packs que requieren aprobación manual: rechaza la solicitud de inscripción.',
        ),
        (
          Icons.person_remove_outlined,
          AtryumStyle.ember,
          'Revocar inscripción',
          'Abre una confirmación. Si confirmas, el alumno perderá su plaza en el pack.',
        ),
      ],
    ];

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Qué hace cada acción?'),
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
                  if (icon != null) ...[
                    Icon(icon, color: color),
                    const SizedBox(width: 12),
                  ],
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
  Widget build(BuildContext context) =>
      AtryumEditorialTypography.scope(context, _buildEditorial);

  Widget _buildEditorial(BuildContext context) {
    final sessionStart = widget.sessionStart;
    final typeLabel = widget.targetType == RegistrantsTargetType.pack
        ? 'Pack'
        : 'Sesión';
    return AtryumScaffold(
      appBar: AppBar(
        toolbarHeight:
            (sessionStart == null ? 86 : 104) +
            (MediaQuery.textScalerOf(context).scale(30) - 30).clamp(0, 100),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              typeLabel,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontSize: 29, height: 1.05),
            ),
            Text(
              widget.targetName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (sessionStart != null)
              Text(
                widget.sessionEnd != null
                    ? '${formatSessionDate(sessionStart)} · ${formatSessionTime(sessionStart)} – ${formatSessionTime(widget.sessionEnd!)}'
                    : '${formatSessionDate(sessionStart)} · ${formatSessionTime(sessionStart)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: 'Información',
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
          return CustomScrollView(
            slivers: [
              _group(context, 'Reservas', activeRegistrants, columns: true),
              if (pendingRegistrants.isNotEmpty)
                _group(context, 'Solicitudes pendientes', pendingRegistrants),
              if (waitlistedRegistrants.isNotEmpty)
                _group(context, 'Lista de espera', waitlistedRegistrants),
            ],
          );
        },
      ),
    );
  }
}
