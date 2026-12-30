import 'event.dart';
import 'popular_profile.dart';

class ExploreSections {
  final List<Event> nearYou;
  final List<Event> favorites;
  final List<Event> forYou;
  final List<Event> castings;
  final List<PopularProfile> popularProfiles;
  final bool viewerHasCity;

  const ExploreSections({
    required this.nearYou,
    required this.favorites,
    required this.forYou,
    required this.castings,
    required this.popularProfiles,
    required this.viewerHasCity,
  });

  factory ExploreSections.fromJson(Map<String, dynamic> json) =>
      ExploreSections(
        nearYou: (json['nearYou'] as List<dynamic>)
            .map((e) => Event.fromJson(e as Map<String, dynamic>))
            .toList(),
        favorites: (json['favorites'] as List<dynamic>? ?? const [])
            .map((e) => Event.fromJson(e as Map<String, dynamic>))
            .toList(),
        forYou: (json['forYou'] as List<dynamic>)
            .map((e) => Event.fromJson(e as Map<String, dynamic>))
            .toList(),
        castings: (json['castings'] as List<dynamic>)
            .map((e) => Event.fromJson(e as Map<String, dynamic>))
            .toList(),
        popularProfiles: (json['popularProfiles'] as List<dynamic>)
            .map((p) => PopularProfile.fromJson(p as Map<String, dynamic>))
            .toList(),
        viewerHasCity:
            (json['viewerHasCity'] as bool?) ??
            (json['viewerHasLocation'] as bool),
      );
}
