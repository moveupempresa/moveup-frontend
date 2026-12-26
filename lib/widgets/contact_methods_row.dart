import '../constants/atryum_style.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/contact_info.dart';
import '../models/profile.dart';
import '../models/user.dart';

IconData _socialIcon(String platform) => switch (platform) {
  'instagram' => Icons.camera_alt_outlined,
  'tiktok' => Icons.music_note_outlined,
  'youtube' => Icons.play_circle_outline,
  'facebook' => Icons.facebook_outlined,
  'twitter' => Icons.alternate_email,
  _ => Icons.link,
};

String _socialLabel(String platform) => switch (platform) {
  'instagram' => 'Instagram',
  'tiktok' => 'TikTok',
  'youtube' => 'YouTube',
  'facebook' => 'Facebook',
  'twitter' => 'Twitter / X',
  _ => platform,
};

String _socialUrl(String platform, String value) {
  if (value.startsWith('http')) return value;
  final base = switch (platform) {
    'instagram' => 'https://instagram.com/',
    'tiktok' => 'https://tiktok.com/@',
    'youtube' => 'https://youtube.com/@',
    'facebook' => 'https://facebook.com/',
    'twitter' => 'https://x.com/',
    _ => '',
  };
  return '$base$value';
}

/// Displays a user's chosen contact methods (Teléfono / Email / Red
/// social) - either as tappable chips laid out inline (an event's
/// "Contactar con el creador" section), or as a single "Contacto" button
/// that reveals those same options in a sheet (profile header), depending
/// on [asButton].
class ContactMethodsRow extends StatelessWidget {
  final String? phone;
  final String? email;
  final String? socialPlatform;
  final String? socialValue;
  final WrapAlignment alignment;
  final bool asButton;

  const ContactMethodsRow({
    super.key,
    this.phone,
    this.email,
    this.socialPlatform,
    this.socialValue,
    this.alignment = WrapAlignment.start,
    this.asButton = false,
  });

  factory ContactMethodsRow.fromContactInfo(
    ContactInfo? contact, {
    WrapAlignment alignment = WrapAlignment.start,
    bool asButton = false,
  }) => ContactMethodsRow(
    phone: contact?.phone,
    email: contact?.email,
    socialPlatform: contact?.socialPlatform,
    socialValue: contact?.socialValue,
    alignment: alignment,
    asButton: asButton,
  );

  /// For the signed-in user's own profile, where their [User]/[Profile] are
  /// already loaded - no need for the server to resolve the methods first.
  factory ContactMethodsRow.fromProfile({
    required User user,
    required Profile profile,
    WrapAlignment alignment = WrapAlignment.start,
    bool asButton = false,
  }) {
    final cm = profile.contactMethods;
    final platform = cm.socialEnabled ? cm.socialPlatform : null;
    return ContactMethodsRow(
      phone: cm.phone ? user.phone : null,
      email: cm.email ? user.email : null,
      socialPlatform: platform,
      socialValue: platform != null
          ? _socialLinkValueFor(profile, platform)
          : null,
      alignment: alignment,
      asButton: asButton,
    );
  }

  static String? _socialLinkValueFor(Profile profile, String platform) {
    final value = switch (platform) {
      'instagram' => profile.socialLinks.instagram,
      'tiktok' => profile.socialLinks.tiktok,
      'youtube' => profile.socialLinks.youtube,
      'facebook' => profile.socialLinks.facebook,
      'twitter' => profile.socialLinks.twitter,
      _ => '',
    };
    return value.isEmpty ? null : value;
  }

  Future<void> _open(BuildContext context, Uri uri) async {
    final launched = await launchUrl(uri);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No se pudo abrir')));
    }
  }

  List<(IconData, String, Uri)> _entries() => [
    if (phone != null) (Icons.phone_outlined, phone!, Uri.parse('tel:$phone')),
    if (email != null)
      (Icons.email_outlined, email!, Uri.parse('mailto:$email')),
    if (socialValue != null && socialPlatform != null)
      (
        _socialIcon(socialPlatform!),
        _socialLabel(socialPlatform!),
        Uri.parse(_socialUrl(socialPlatform!, socialValue!)),
      ),
  ];

  Future<void> _showSheet(
    BuildContext context,
    List<(IconData, String, Uri)> entries,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: entries
              .map(
                (e) => ListTile(
                  leading: Icon(e.$1),
                  title: Text(e.$2),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _open(context, e.$3);
                  },
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entries = _entries();
    if (entries.isEmpty) return const SizedBox.shrink();

    if (asButton) {
      return TextButton.icon(
        style: AtryumStyle.profileAction(context),
        onPressed: () => _showSheet(context, entries),
        icon: const Icon(Icons.mail_outline, size: 18),
        label: const Text('Contacto'),
      );
    }

    return Wrap(
      alignment: alignment,
      spacing: 8,
      runSpacing: 4,
      children: entries
          .map(
            (e) => ActionChip(
              avatar: Icon(e.$1, size: 18),
              label: Text(e.$2),
              onPressed: () => _open(context, e.$3),
            ),
          )
          .toList(),
    );
  }
}
