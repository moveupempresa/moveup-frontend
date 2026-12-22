import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../constants/atryum_style.dart';
import '../models/popular_profile.dart';

/// Compact avatar card for the "Perfiles populares" horizontal row.
class ProfileMiniCard extends StatelessWidget {
  final PopularProfile profile;
  final VoidCallback onTap;

  const ProfileMiniCard({
    super.key,
    required this.profile,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 100,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AtryumStyle(context).stroke),
                ),
                child: CircleAvatar(
                  radius: 32,
                  backgroundColor: AtryumStyle.blue,
                  foregroundColor: AtryumStyle.white,
                  backgroundImage: profile.profileImage != null
                      ? NetworkImage(ApiConfig.mediaUrl(profile.profileImage!))
                      : null,
                  child: profile.profileImage == null
                      ? Text(
                          profile.name.isNotEmpty
                              ? profile.name[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                            fontSize: 20,
                            color: AtryumStyle.white,
                          ),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                profile.name,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
              Text(
                profile.followersCount == 1
                    ? '1 seguidor'
                    : '${profile.followersCount} seguidores',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.outline,
                  fontSize: 11,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
