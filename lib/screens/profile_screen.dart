import 'package:flutter/material.dart';
import '../widgets/atryum_controls.dart';

import '../config/api_config.dart';
import '../models/event.dart';
import '../models/profile.dart';
import '../models/user.dart';
import '../services/event_service.dart';
import '../services/user_service.dart';
import '../widgets/cv_link.dart';
import '../widgets/events_locked_banner.dart';
import '../widgets/image_viewer_dialog.dart';
import '../widgets/contact_methods_row.dart';
import '../widgets/notification_bell_button.dart';
import '../widgets/profile_events_section.dart';
import '../widgets/sliver_tab_bar_delegate.dart';
import '../widgets/social_links_row.dart';
import 'edit_profile_screen.dart';
import 'event_detail_screen.dart';
import 'network_screen.dart';
import 'settings/contact_methods_screen.dart';
import 'settings/pro_plan_screen.dart';
import 'settings_screen.dart';

class ProfileScreen extends StatefulWidget {
  final User user;
  final Profile profile;
  final String token;
  final bool hasUnreadNotifications;
  final VoidCallback onNotificationsTap;

  const ProfileScreen({
    super.key,
    required this.user,
    required this.profile,
    required this.token,
    required this.hasUnreadNotifications,
    required this.onNotificationsTap,
  });

  @override
  ProfileScreenState createState() => ProfileScreenState();
}

class ProfileScreenState extends State<ProfileScreen> {
  late Profile _profile;
  late User _user;
  List<Event>? _events;
  bool _loadingEvents = false;
  String? _eventsError;
  int? _followingCount;
  int? _followersCount;
  int? _favoritesCount;

  @override
  void initState() {
    super.initState();
    _profile = widget.profile;
    _user = widget.user;
    if (_user.subscriptionPlan == SubscriptionPlan.pro) {
      _loadEvents();
    }
    _loadNetworkCounts();
  }

  Future<void> _loadNetworkCounts() async {
    try {
      final results = await Future.wait([
        UserService.getMyFollowing(token: widget.token),
        UserService.getMyFollowers(token: widget.token),
        UserService.getMyFavorites(token: widget.token),
      ]);
      if (mounted) {
        setState(() {
          _followingCount = results[0].length;
          _followersCount = results[1].length;
          _favoritesCount = results[2].length;
        });
      }
    } catch (_) {
      // Leave the stats row showing nothing if this background fetch fails.
    }
  }

  void _openNetwork(NetworkMode mode) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => NetworkScreen(
              token: widget.token,
              currentUserId: _user.id,
              initialMode: mode,
            ),
          ),
        )
        .then((_) => _loadNetworkCounts());
  }

  Future<void> _loadEvents() async {
    setState(() {
      _loadingEvents = true;
      _eventsError = null;
    });
    try {
      final events = await EventService.getMyEvents(token: widget.token);
      if (mounted) {
        setState(
          () => _events = events
              .where((e) => e.status != EventStatus.draft)
              .toList(),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _eventsError = e.toString());
    } finally {
      if (mounted) setState(() => _loadingEvents = false);
    }
  }

  void refreshEvents() {
    if (_user.subscriptionPlan == SubscriptionPlan.pro) _loadEvents();
  }

  Future<void> _editProfile() async {
    final updated = await Navigator.of(context).push<Profile>(
      MaterialPageRoute(
        builder: (_) =>
            EditProfileScreen(profile: _profile, token: widget.token),
      ),
    );
    if (updated != null) setState(() => _profile = updated);
  }

  @override
  Widget build(BuildContext context) {
    final name = _profile.displayName.isNotEmpty
        ? _profile.displayName
        : _user.username;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const AtryumTitle('Perfil'),
        actions: [
          NotificationBellButton(
            hasUnread: widget.hasUnreadNotifications,
            onTap: widget.onNotificationsTap,
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Configuración',
            onPressed: () async {
              final result = await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SettingsScreen(
                    token: widget.token,
                    user: _user,
                    profile: _profile,
                  ),
                ),
              );
              if (result != null) {
                final (updatedUser, updatedProfile) =
                    result as (User?, Profile?);
                setState(() {
                  if (updatedUser != null) _user = updatedUser;
                  if (updatedProfile != null) _profile = updatedProfile;
                });
              }
            },
          ),
        ],
      ),
      body: DefaultTabController(
        length: 2,
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            SliverToBoxAdapter(child: _buildHeader(context, name)),
            SliverPersistentHeader(
              pinned: true,
              delegate: SliverTabBarDelegate(
                const AtryumTabStrip(tabs: [Text('Galería'), Text('Eventos')]),
              ),
            ),
          ],
          body: TabBarView(
            children: [_buildGaleriaTab(context), _buildEventosTab(context)],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, String name) {
    final locationText = [
      _profile.city,
      _profile.country,
    ].where((s) => s.isNotEmpty).join(', ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 38,
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                backgroundImage: _profile.profileImage != null
                    ? NetworkImage(ApiConfig.mediaUrl(_profile.profileImage!))
                    : null,
                child: _profile.profileImage == null
                    ? Text(
                        name.isNotEmpty ? name[0].toUpperCase() : '?',
                        style: Theme.of(context).textTheme.headlineMedium,
                      )
                    : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            name,
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.bold),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (_user.subscriptionPlan == SubscriptionPlan.pro) ...[
                          const SizedBox(width: 6),
                          const _ProBadge(),
                        ],
                      ],
                    ),
                    if (_profile.artisticName.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        _profile.artisticName,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                    if (locationText.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: Theme.of(context).colorScheme.outline,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              locationText,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.outline,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (_profile.experience > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${_profile.experience} ${_profile.experience == 1 ? 'año' : 'años'} de experiencia',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            _profile.bio.isNotEmpty ? _profile.bio : 'Sin biografía',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontStyle: _profile.bio.isEmpty
                  ? FontStyle.italic
                  : FontStyle.normal,
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
          const SizedBox(height: 20),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: IntrinsicHeight(
                child: Row(
                  children: [
                    Expanded(
                      child: _NetworkStat(
                        count: _followersCount,
                        label: 'Seguidores',
                        onTap: () => _openNetwork(NetworkMode.followers),
                      ),
                    ),
                    const VerticalDivider(width: 1, thickness: 1),
                    Expanded(
                      child: _NetworkStat(
                        count: _followingCount,
                        label: 'Seguidos',
                        onTap: () => _openNetwork(NetworkMode.following),
                      ),
                    ),
                    const VerticalDivider(width: 1, thickness: 1),
                    Expanded(
                      child: _NetworkStat(
                        count: _favoritesCount,
                        label: 'Favoritos',
                        onTap: () => _openNetwork(NetworkMode.favorites),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              if (_profile.cvUrl.isNotEmpty) CvLink(cvUrl: _profile.cvUrl),
              SocialLinksRow(socialLinks: _profile.socialLinks),
              if (_profile.contactMethods.hasAny)
                ContactMethodsRow.fromProfile(
                  user: _user,
                  profile: _profile,
                  asButton: true,
                ),
            ],
          ),
          if (!_profile.contactMethods.hasAny) ...[
            const SizedBox(height: 16),
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: ListTile(
                leading: Icon(
                  Icons.warning_amber_outlined,
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
                title: Text(
                  'Añade un método de contacto',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
                subtitle: Text(
                  'Teléfono, email o red social, para que puedan contactarte',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
                onTap: () async {
                  final result = await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ContactMethodsScreen(
                        token: widget.token,
                        user: _user,
                        profile: _profile,
                      ),
                    ),
                  );
                  if (result != null) {
                    final (updatedUser, updatedProfile) =
                        result as (User, Profile);
                    setState(() {
                      _user = updatedUser;
                      _profile = updatedProfile;
                    });
                  }
                },
              ),
            ),
          ],
          const SizedBox(height: 24),
          Center(
            child: OutlinedButton(
              onPressed: _editProfile,
              child: const Text('Editar perfil'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGaleriaTab(BuildContext context) {
    if (_profile.gallery.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          Icon(
            Icons.photo_library_outlined,
            size: 40,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(height: 12),
          Text(
            'Sin imágenes todavía',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
        ],
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
        childAspectRatio: 0.75,
      ),
      itemCount: _profile.gallery.length,
      itemBuilder: (context, index) {
        final album = _profile.gallery[index];
        final isVideo = album.isVideo;
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            fit: StackFit.expand,
            children: [
              GestureDetector(
                onTap: isVideo
                    ? null
                    : () => showImageViewer(
                        context,
                        album.urls.map(ApiConfig.mediaUrl).toList(),
                      ),
                child: isVideo
                    ? Container(
                        color: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerHighest,
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.play_circle_outline,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          size: 32,
                        ),
                      )
                    : Image.network(
                        ApiConfig.mediaUrl(album.urls.first),
                        fit: BoxFit.cover,
                      ),
              ),
              if (album.urls.length > 1)
                Positioned(
                  bottom: 4,
                  left: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.photo_library,
                          size: 11,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${album.urls.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEventosTab(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ProfileEventsSection(
          events: _events,
          isLoading: _loadingEvents,
          error: _eventsError,
          onRetry: _loadEvents,
          emptyMessage: 'Todavía no tienes eventos publicados',
          showCalendarToggle: false,
          showPendingApprovalBadges: true,
          lockedBanner: _user.subscriptionPlan == SubscriptionPlan.free
              ? EventsLockedBanner(
                  onUpgrade: () async {
                    final updatedUser = await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ProPlanScreen(
                          token: widget.token,
                          subscriptionPlan: SubscriptionPlan.free,
                        ),
                      ),
                    );
                    if (updatedUser != null) {
                      setState(() => _user = updatedUser);
                      _loadEvents();
                    }
                  },
                )
              : null,
          onEventTap: (e) async {
            final changed = await Navigator.of(context).push<bool>(
              MaterialPageRoute(
                builder: (_) => EventDetailScreen(
                  token: widget.token,
                  event: e,
                  currentUserId: _user.id,
                ),
              ),
            );
            if (changed == true) _loadEvents();
          },
        ),
      ],
    );
  }
}

class _NetworkStat extends StatelessWidget {
  final int? count;
  final String label;
  final VoidCallback onTap;

  const _NetworkStat({
    required this.count,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
          children: [
            Text(
              count != null ? '$count' : '-',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Shown only on the account holder's own profile (profile_screen.dart) -
// the Pro status is private, so public_profile_screen.dart never renders it.
class _ProBadge extends StatelessWidget {
  const _ProBadge();

  @override
  Widget build(BuildContext context) {
    final color = Colors.amber.shade800;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.workspace_premium, size: 12, color: color),
          const SizedBox(width: 2),
          Text(
            'PRO',
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
