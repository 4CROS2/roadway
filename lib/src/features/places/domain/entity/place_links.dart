import 'package:roadway/src/features/places/domain/entity/place.dart';

/// Links that hand a place over to the phone: call it, open its website, or
/// get directions in the system's maps app.
abstract final class PlaceLinks {
  /// `tel:` link, or null without a phone number.
  static Uri? call(Place place) {
    final String? phone = place.phone?.replaceAll(RegExp(r'[^\d+]'), '');
    if (phone == null || phone.isEmpty) return null;
    return Uri(scheme: 'tel', path: phone);
  }

  /// The website, or null without a usable http(s) address.
  static Uri? website(Place place) {
    final String? raw = place.website?.trim();
    if (raw == null || raw.isEmpty) return null;
    final Uri? uri = Uri.tryParse(raw.contains('://') ? raw : 'https://$raw');
    if (uri == null || !uri.hasAuthority) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    return uri;
  }

  /// Driving directions to the place: Apple Maps on Apple platforms, else a
  /// Google Maps link, which Android opens in the maps app of choice.
  static Uri directions(Place place, {required bool apple}) {
    final String destination =
        '${place.point.latitude.toStringAsFixed(6)},'
        '${place.point.longitude.toStringAsFixed(6)}';
    if (apple) {
      return Uri.https('maps.apple.com', '/', <String, String>{
        'daddr': destination,
        'dirflg': 'd',
        'q': place.name,
      });
    }
    return Uri.https('www.google.com', '/maps/dir/', <String, String>{
      'api': '1',
      'destination': destination,
      'travelmode': 'driving',
    });
  }
}
