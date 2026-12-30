import 'package:flutter/material.dart';
import '../constants/atryum_typography.dart';
import '../widgets/atryum_card.dart';
import '../widgets/atryum_controls.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../config/api_config.dart';
import '../models/event.dart';
import '../models/pack.dart';
import '../models/session.dart';
import '../services/app_location_service.dart';
import '../services/auth_service.dart';
import '../services/event_service.dart';
import '../services/registration_service.dart';
import '../utils/session_format.dart';
import '../utils/story_card_capture.dart';
import '../widgets/contact_methods_row.dart';
import '../widgets/finished_badge.dart';
import '../widgets/reservation_confirmation_sheet.dart';
import '../widgets/sessions_section.dart';
import '../widgets/signup_action_button.dart';
import '../widgets/video_player_view.dart';
import 'event_form_screen.dart';
import 'pack_detail_screen.dart';
import 'public_profile_screen.dart';
import 'registrants_screen.dart';

class EventDetailScreen extends StatefulWidget {
  final Event event;
  final String token;
  final String currentUserId;

  const EventDetailScreen({
    super.key,
    required this.event,
    required this.token,
    required this.currentUserId,
  });

  @override
  State<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<EventDetailScreen> {
  bool _isDeleting = false;
  bool _isTogglingSave = false;
  bool _isSharingStory = false;
  late bool _isSaved = widget.event.isSaved;
  int _heroCoverPage = 0;

  @override
  void initState() {
    super.initState();
    AppLocationService.saveOpenEvent(widget.event.id);
  }

  @override
  void dispose() {
    AppLocationService.saveOpenEvent(null);
    super.dispose();
  }

  List<Widget> _coverSlides(BuildContext context, Event event) {
    final slides = <Widget>[];
    if (event.coverImageUrl != null) {
      slides.add(
        Container(
          color: Colors.black,
          alignment: Alignment.center,
          child: Image.network(
            ApiConfig.mediaUrl(event.coverImageUrl!),
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => Icon(
              Icons.image_not_supported_outlined,
              size: 48,
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
          ),
        ),
      );
    }
    if (event.coverVideoUrl != null) {
      slides.add(
        VideoPlayerView(networkUrl: ApiConfig.mediaUrl(event.coverVideoUrl!)),
      );
    }
    return slides;
  }

  Widget _buildCoverCarousel(BuildContext context, Event event) {
    final slides = _coverSlides(context, event);
    if (slides.isEmpty) {
      return const AtryumCover();
    }
    if (slides.length == 1) return slides.first;
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView(
          onPageChanged: (i) => setState(() => _heroCoverPage = i),
          children: slides,
        ),
        Positioned(
          bottom: 12,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              slides.length,
              (i) => Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _heroCoverPage == i
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.5),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _toggleSave() async {
    setState(() => _isTogglingSave = true);
    try {
      final isSaved = _isSaved
          ? await EventService.unsaveEvent(
              token: widget.token,
              eventId: widget.event.id,
            )
          : await EventService.saveEvent(
              token: widget.token,
              eventId: widget.event.id,
            );
      if (mounted) setState(() => _isSaved = isSaved);
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _isTogglingSave = false);
    }
  }

  Future<void> _shareToStory() async {
    setState(() => _isSharingStory = true);
    try {
      final file = await captureEventStoryCard(
        context: context,
        event: widget.event,
      );
      if (!mounted) return;
      if (file == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo preparar la imagen para compartir'),
          ),
        );
        return;
      }
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
    } finally {
      if (mounted) setState(() => _isSharingStory = false);
    }
  }

  Future<void> _copyEventLink() async {
    await Clipboard.setData(
      ClipboardData(text: ApiConfig.eventUrl(widget.event.id)),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Enlace copiado')));
  }

  Future<void> _editEvent() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            EventFormScreen(token: widget.token, event: widget.event),
      ),
    );
    if (changed == true && mounted) Navigator.of(context).pop(true);
  }

  Future<void> _deleteEvent() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar evento?'),
        content: Text(
          'Se eliminará "${widget.event.title}" junto con sus sesiones y packs. Esta acción no se puede deshacer.',
        ),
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
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isDeleting = true);
    try {
      await EventService.deleteEvent(
        token: widget.token,
        eventId: widget.event.id,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
        setState(() => _isDeleting = false);
      }
    }
  }

  Widget _buildSessionCard(
    Session s,
    String eventId,
    bool isOwner,
    bool allowDirectSignup,
  ) {
    final card = _SessionCard(
      session: s,
      token: widget.token,
      eventId: eventId,
      isOwner: isOwner,
      allowDirectSignup: allowDirectSignup,
      requiresPhoneNumber: widget.event.requiresPhoneNumber,
      termsUrl: widget.event.termsUrl,
    );
    if (!isOwner) return card;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RegistrantsScreen(
            token: widget.token,
            currentUserId: widget.currentUserId,
            eventId: eventId,
            targetType: RegistrantsTargetType.session,
            targetId: s.id,
            targetName: s.name,
            sessionStart: s.startDatetime,
            sessionEnd: s.endDatetime,
          ),
        ),
      ),
      child: card,
    );
  }

  Widget _buildPackCard(
    Pack p,
    String eventId,
    List<Session> sessions,
    bool isOwner,
    String organizerName,
  ) {
    final card = _PackCard(
      pack: p,
      sessions: sessions,
      token: widget.token,
      eventId: eventId,
      eventTitle: widget.event.title,
      eventLocation: [
        widget.event.city,
        widget.event.country,
      ].where((s) => s.trim().isNotEmpty).join(', '),
      isOwner: isOwner,
      organizerName: organizerName,
      requiresPhoneNumber: widget.event.requiresPhoneNumber,
      termsUrl: widget.event.termsUrl,
    );
    if (!isOwner) return card;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => RegistrantsScreen(
            token: widget.token,
            currentUserId: widget.currentUserId,
            eventId: eventId,
            targetType: RegistrantsTargetType.pack,
            targetId: p.id,
            targetName: p.name,
            sessions: sessions,
            paymentType: p.paymentType,
            approvalMode: p.approvalMode,
          ),
        ),
      ),
      child: card,
    );
  }

  @override
  Widget build(BuildContext context) =>
      AtryumEditorialTypography.scope(context, _buildEditorial);

  Widget _buildEditorial(BuildContext context) {
    final event = widget.event;
    final sessions = event.sessions ?? [];
    final packs = event.packs ?? [];
    final isOwner = event.ownerUserId == widget.currentUserId;

    return AtryumScaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 240,
            backgroundColor: Theme.of(context).colorScheme.surface,
            leading: Center(
              child: Material(
                shape: const CircleBorder(),
                color: Theme.of(
                  context,
                ).colorScheme.surface.withValues(alpha: .86),
                child: const BackButton(),
              ),
            ),
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: _buildCoverCarousel(context, event),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(20),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        event.title,
                        style: AtryumTypography.eventTitle(
                          21,
                        ).forScreen(context, weight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      icon: _isSharingStory
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.ios_share),
                      tooltip: 'Compartir en historia',
                      onPressed: _isSharingStory ? null : _shareToStory,
                    ),
                    IconButton(
                      icon: const Icon(Icons.link),
                      tooltip: 'Copiar enlace',
                      onPressed: _copyEventLink,
                    ),
                    if (!isOwner)
                      IconButton(
                        icon: _isTogglingSave
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                _isSaved
                                    ? Icons.bookmark
                                    : Icons.bookmark_outline,
                              ),
                        tooltip: _isSaved
                            ? 'Quitar de guardados'
                            : 'Guardar evento',
                        onPressed: _isTogglingSave ? null : _toggleSave,
                      ),
                    if (isOwner) ...[
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: 'Editar evento',
                        onPressed: _isDeleting ? null : _editEvent,
                      ),
                      IconButton(
                        icon: _isDeleting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.delete_outline),
                        tooltip: 'Eliminar evento',
                        onPressed: _isDeleting ? null : _deleteEvent,
                      ),
                    ],
                  ],
                ),
                if (!isOwner && event.organizerName.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PublicProfileScreen(
                          token: widget.token,
                          userId: event.ownerUserId,
                          currentUserId: widget.currentUserId,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.person_outline,
                          size: 15,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Organizado por ${event.organizerName}',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              )
                              .forScreen(context, weight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                _InfoRow(
                  icon: Icons.place_outlined,
                  text: [
                    event.city,
                    event.country,
                  ].where((s) => s.isNotEmpty).join(', '),
                ),
                const SizedBox(height: 8),
                _InfoRow(
                  icon: Icons.category_outlined,
                  text: event.eventTypeLabel,
                ),
                const SizedBox(height: 8),
                _InfoRow(
                  icon: event.locationType == LocationType.online
                      ? Icons.videocam_outlined
                      : Icons.location_on_outlined,
                  text: event.locationType.label,
                ),
                const SizedBox(height: 20),
                if (event.description.isNotEmpty) ...[
                  Text(
                    'Descripción',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    event.description,
                    style: AtryumTypography.reading(14).forScreen(context),
                  ),
                  const SizedBox(height: 20),
                ],
                if (event.style.isNotEmpty) ...[
                  Text(
                    'Estilos',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: event.style
                        .map(
                          (s) => Chip(
                            label: Text(s),
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 20),
                ],
                if (!isOwner && (event.creatorContact?.hasAny ?? false)) ...[
                  Text(
                    'Contactar con el creador del evento',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  ContactMethodsRow.fromContactInfo(event.creatorContact),
                  const SizedBox(height: 20),
                ],
                // Students only see the event-level sessions list when the
                // event has no packs (reservationEnabled: false) - that's
                // the only case where a session is directly bookable.
                // Otherwise sessions only matter inside each pack, which
                // students now reach via PackDetailScreen.
                if (isOwner || !event.reservationEnabled)
                  SessionsSection(
                    items: sessions,
                    startOf: (s) => s.startDatetime,
                    cardBuilder: (s) => _buildSessionCard(
                      s,
                      event.id,
                      isOwner,
                      !event.reservationEnabled,
                    ),
                  ),
                if (event.reservationEnabled) ...[
                  const SizedBox(height: 24),
                  Text(
                    'Packs',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (packs.isEmpty)
                    Text(
                      'Sin packs',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    )
                  else
                    ...packs.map(
                      (p) => _buildPackCard(
                        p,
                        event.id,
                        sessions,
                        isOwner,
                        event.organizerName,
                      ),
                    ),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _InfoRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Theme.of(context).colorScheme.outline),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.forScreen(context, weight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}

class _SessionCard extends StatefulWidget {
  final Session session;
  final String token;
  final String eventId;
  final bool isOwner;
  final bool allowDirectSignup;
  final bool requiresPhoneNumber;
  final String? termsUrl;

  const _SessionCard({
    required this.session,
    required this.token,
    required this.eventId,
    required this.isOwner,
    required this.allowDirectSignup,
    this.requiresPhoneNumber = false,
    this.termsUrl,
  });

  @override
  State<_SessionCard> createState() => _SessionCardState();
}

class _SessionCardState extends State<_SessionCard> {
  late int _confirmedCount = widget.session.confirmedCount;
  late bool _isSignedUp = widget.session.isSignedUp;
  late bool _isWaitlisted = widget.session.isWaitlisted;
  bool _isLoading = false;

  bool get _isFull =>
      !widget.session.isUnlimitedCapacity &&
      widget.session.capacity != null &&
      _confirmedCount >= widget.session.capacity!;

  bool get _isPast => widget.session.endDatetime.isBefore(DateTime.now());

  void _showError(Object e) {
    if (e is AuthException && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<bool> _confirmCancel() async {
    final session = widget.session;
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
                '¿Quieres cancelar tu reserva?',
                style: Theme.of(
                  ctx,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.calendar_month_outlined,
                    color: Theme.of(ctx).colorScheme.outline,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SESIÓN',
                          style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                            color: Theme.of(ctx).colorScheme.outline,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          session.name,
                          style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${formatSessionDate(session.startDatetime)} · '
                          '${formatSessionTime(session.startDatetime)} – '
                          '${formatSessionTime(session.endDatetime)}',
                          style: Theme.of(ctx).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: Theme.of(ctx).colorScheme.error,
                ),
                child: const Text('Confirmar cancelación'),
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

  Future<void> _toggleSignUp() async {
    String? phone;
    if (_isSignedUp) {
      if (!await _confirmCancel()) return;
    } else if (widget.requiresPhoneNumber || widget.termsUrl != null) {
      phone = await showReservationConfirmationSheet(
        context: context,
        requiresPhoneNumber: widget.requiresPhoneNumber,
        termsUrl: widget.termsUrl,
      );
      if (phone == null) return;
    }
    setState(() => _isLoading = true);
    try {
      final (status, count) = _isSignedUp
          ? await RegistrationService.cancelSessionSignUp(
              token: widget.token,
              eventId: widget.eventId,
              sessionId: widget.session.id,
            )
          : await RegistrationService.signUpForSession(
              token: widget.token,
              eventId: widget.eventId,
              sessionId: widget.session.id,
              phone: phone,
            );
      if (mounted) {
        setState(() {
          _isSignedUp = status == 'confirmed';
          _confirmedCount = count;
        });
      }
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleWaitlist() async {
    setState(() => _isLoading = true);
    try {
      final (status, count) = _isWaitlisted
          ? await RegistrationService.leaveSessionWaitlist(
              token: widget.token,
              eventId: widget.eventId,
              sessionId: widget.session.id,
            )
          : await RegistrationService.joinSessionWaitlist(
              token: widget.token,
              eventId: widget.eventId,
              sessionId: widget.session.id,
            );
      if (mounted) {
        setState(() {
          _isWaitlisted = status == 'waitlisted';
          _confirmedCount = count;
        });
      }
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final start = session.startDatetime.toLocal();
    final end = session.endDatetime.toLocal();
    final colorScheme = Theme.of(context).colorScheme;
    final isPast = _isPast;

    return AtryumCard(
      margin: const EdgeInsets.only(bottom: 12),
      color: isPast ? colorScheme.surfaceContainerHighest : null,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    session.name,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: isPast ? colorScheme.outline : null,
                    ),
                  ),
                ),
                if (isPast) ...[
                  const SizedBox(width: 8),
                  const FinishedBadge(label: 'Finalizada'),
                ] else if (!session.isUnlimitedCapacity &&
                    session.capacity != null) ...[
                  const SizedBox(width: 8),
                  _CapacityBadge(
                    confirmedCount: _confirmedCount,
                    capacity: session.capacity!,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.calendar_today_outlined, size: 14),
                const SizedBox(width: 6),
                Text(
                  formatSessionDate(start),
                  style: AtryumTypography.numeric(
                    context,
                    Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                const Icon(Icons.access_time_outlined, size: 14),
                const SizedBox(width: 6),
                Text(
                  '${formatSessionTime(start)} – ${formatSessionTime(end)}',
                  style: AtryumTypography.numeric(
                    context,
                    Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            if (session.address != null && session.address!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.place_outlined, size: 14),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      session.address!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.people_outline, size: 14),
                const SizedBox(width: 6),
                Text(
                  session.isUnlimitedCapacity
                      ? 'Aforo ilimitado'
                      : session.capacity != null
                      ? '$_confirmedCount / ${session.capacity} personas'
                      : 'Aforo no especificado',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            if (!widget.isOwner && widget.allowDirectSignup) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: SignupActionButton(
                  isFull: _isFull,
                  isPast: isPast,
                  isSignedUp: _isSignedUp,
                  isWaitlisted: _isWaitlisted,
                  isLoading: _isLoading,
                  onToggleSignUp: _toggleSignUp,
                  onToggleWaitlist: _toggleWaitlist,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CapacityBadge extends StatelessWidget {
  final int confirmedCount;
  final int capacity;

  const _CapacityBadge({required this.confirmedCount, required this.capacity});

  @override
  Widget build(BuildContext context) {
    final ratio = capacity == 0 ? 1.0 : confirmedCount / capacity;
    final Color color;
    if (ratio >= 1.0) {
      color = Colors.red.shade700;
    } else if (ratio >= 0.7) {
      color = Colors.amber.shade800;
    } else {
      color = Colors.green.shade700;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color, width: 1),
      ),
      child: Text(
        '$confirmedCount/$capacity',
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

IconData _packPaymentIcon(PaymentType type) => switch (type) {
  PaymentType.online => Icons.open_in_new,
  PaymentType.offline => Icons.money,
  PaymentType.bizum => Icons.phone_android,
  PaymentType.bankTransfer => Icons.account_balance,
};

class _PackCard extends StatefulWidget {
  final Pack pack;
  final List<Session> sessions;
  final String token;
  final String eventId;
  final String eventTitle;
  final String eventLocation;
  final bool isOwner;
  final String organizerName;
  final bool requiresPhoneNumber;
  final String? termsUrl;

  const _PackCard({
    required this.pack,
    required this.sessions,
    required this.token,
    required this.eventId,
    required this.eventTitle,
    required this.eventLocation,
    required this.isOwner,
    required this.organizerName,
    this.requiresPhoneNumber = false,
    this.termsUrl,
  });

  @override
  State<_PackCard> createState() => _PackCardState();
}

class _PackCardState extends State<_PackCard> {
  late final int _confirmedCount = widget.pack.confirmedCount;
  late bool _isSignedUp = widget.pack.isSignedUp;
  late bool _isPending = widget.pack.isPending;
  late bool _isAwaitingPayment = widget.pack.isAwaitingPayment;
  late bool _isWaitlisted = widget.pack.isWaitlisted;

  // The whole reserve/pay flow now lives in PackDetailScreen; this card just
  // needs to reflect whatever status it comes back with.
  Future<void> _openPackDetail(BuildContext context) async {
    final result = await Navigator.of(context).push<String?>(
      MaterialPageRoute(
        builder: (_) => PackDetailScreen(
          token: widget.token,
          eventId: widget.eventId,
          eventTitle: widget.eventTitle,
          eventLocation: widget.eventLocation,
          pack: widget.pack,
          sessions: widget.sessions,
          organizerName: widget.organizerName,
          requiresPhoneNumber: widget.requiresPhoneNumber,
          termsUrl: widget.termsUrl,
        ),
      ),
    );
    if (mounted) {
      setState(() {
        _isSignedUp = result == 'confirmed';
        _isPending = result == 'pending';
        _isAwaitingPayment = result == 'awaiting_payment';
        _isWaitlisted = result == 'waitlisted';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.isOwner
        ? _buildOwnerCard(context)
        : _buildStudentCard(context);
  }

  Widget _buildOwnerCard(BuildContext context) {
    final pack = widget.pack;
    final priceLabel =
        '${pack.price.toStringAsFixed(2)} ${pack.currency} · ${pack.paymentType.label}';

    final includedSessionNames = pack.sessionIds
        .map((id) => widget.sessions.where((s) => s.id == id).firstOrNull?.name)
        .whereType<String>()
        .toList();
    final candidateSessions = pack.sessionIds
        .map((id) => widget.sessions.where((s) => s.id == id).firstOrNull)
        .whereType<Session>()
        .toList();

    return AtryumCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(pack.name, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.payments_outlined, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      priceLabel,
                      style: AtryumTypography.numeric(
                        context,
                        Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.confirmation_number_outlined, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      pack.packType.label,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.people_outline, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      '$_confirmedCount inscritos',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.rule_outlined, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      'Aprobación ${pack.approvalMode.label.toLowerCase()}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                if (pack.packType == PackType.customizable) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.event_available_outlined, size: 14),
                      const SizedBox(width: 6),
                      Text(
                        pack.maxSelectableSessions != null
                            ? 'Elige hasta ${pack.maxSelectableSessions} sesiones'
                            : 'Elige tus sesiones',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  if (candidateSessions.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.calendar_month_outlined, size: 14),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            candidateSessions.map((s) => s.name).join(', '),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
                if (pack.packType == PackType.fixed &&
                    includedSessionNames.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.calendar_month_outlined, size: 14),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          includedSessionNames.join(', '),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (pack.pendingRequestsCount > 0)
            Positioned(
              top: 8,
              right: 8,
              child: Tooltip(
                message: pack.pendingRequestsCount == 1
                    ? '1 solicitud pendiente de aprobación'
                    : '${pack.pendingRequestsCount} solicitudes pendientes de aprobación',
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.error,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '!',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onError,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  (String?, Color?) _statusBadge(ColorScheme colorScheme) {
    if (_isSignedUp) return ('Reservado', Colors.green.shade700);
    if (_isAwaitingPayment) return ('Pago pendiente', Colors.amber.shade800);
    if (_isPending) return ('Pendiente', colorScheme.primary);
    if (_isWaitlisted) return ('En espera', colorScheme.primary);
    return (null, null);
  }

  // A pack is past once every session it covers has already ended - matches
  // the "every session over" convention used elsewhere (Mis Eventos, etc).
  bool get _isPast {
    final candidateSessions = widget.pack.sessionIds
        .map((id) => widget.sessions.where((s) => s.id == id).firstOrNull)
        .whereType<Session>()
        .toList();
    if (candidateSessions.isEmpty) return false;
    final now = DateTime.now();
    return candidateSessions.every((s) => s.endDatetime.isBefore(now));
  }

  // Closed, student-facing card: just enough to decide whether to open it -
  // name, price and payment method - styled to look clearly tappable. Every
  // other detail (sessions included, reserving, paying) lives in
  // PackDetailScreen now.
  Widget _buildStudentCard(BuildContext context) {
    final pack = widget.pack;
    final colorScheme = Theme.of(context).colorScheme;
    final priceLabel =
        '${pack.price.toStringAsFixed(2)} ${pack.currency} · ${pack.paymentType.label}';
    final (statusLabel, statusColor) = _statusBadge(colorScheme);
    final isPast = _isPast;
    final cardColor = isPast
        ? colorScheme.surfaceContainerHighest
        : colorScheme.primaryContainer;
    final onCardColor = isPast
        ? colorScheme.outline
        : colorScheme.onPrimaryContainer;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openPackDetail(context),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: isPast
                      ? colorScheme.outline
                      : colorScheme.primary,
                  foregroundColor: isPast
                      ? colorScheme.surface
                      : colorScheme.onPrimary,
                  child: Icon(_packPaymentIcon(pack.paymentType)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pack.name,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: onCardColor,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        priceLabel,
                        style: AtryumTypography.numeric(
                          context,
                          Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: onCardColor.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (statusLabel != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor!.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: statusColor),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  )
                else if (isPast)
                  const FinishedBadge(label: 'Finalizado')
                else
                  Icon(Icons.chevron_right, color: onCardColor),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
