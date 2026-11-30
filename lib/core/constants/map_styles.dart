/// Custom Google Maps JSON styles tuned for OdoHUD's AMOLED Dark and Light themes.
class MapStyles {
  MapStyles._();

  /// High-contrast AMOLED Dark navigation style matching #020609 / #1E2026 HUD palette.
  /// Suppresses visual POI clutter so glowing speed-colored route polylines pop clearly.
  static const String amoledDark = '''
[
  {"elementType": "geometry", "stylers": [{"color": "#090D12"}]},
  {"elementType": "labels.icon", "stylers": [{"visibility": "off"}]},
  {"elementType": "labels.text.fill", "stylers": [{"color": "#7B8499"}]},
  {"elementType": "labels.text.stroke", "stylers": [{"color": "#05070A"}]},
  {"featureType": "administrative", "elementType": "geometry", "stylers": [{"color": "#1E2430"}]},
  {"featureType": "administrative.country", "elementType": "labels.text.fill", "stylers": [{"color": "#9AA4B8"}]},
  {"featureType": "administrative.locality", "elementType": "labels.text.fill", "stylers": [{"color": "#AEB7C9"}]},
  {"featureType": "poi", "stylers": [{"visibility": "off"}]},
  {"featureType": "poi.park", "elementType": "geometry", "stylers": [{"visibility": "on"}, {"color": "#0C1512"}]},
  {"featureType": "road", "elementType": "geometry.fill", "stylers": [{"color": "#191E28"}]},
  {"featureType": "road", "elementType": "geometry.stroke", "stylers": [{"color": "#11151C"}]},
  {"featureType": "road", "elementType": "labels.text.fill", "stylers": [{"color": "#80899D"}]},
  {"featureType": "road.arterial", "elementType": "geometry.fill", "stylers": [{"color": "#232936"}]},
  {"featureType": "road.highway", "elementType": "geometry.fill", "stylers": [{"color": "#2C3547"}]},
  {"featureType": "road.highway", "elementType": "geometry.stroke", "stylers": [{"color": "#171C26"}]},
  {"featureType": "road.highway.controlled_access", "elementType": "geometry.fill", "stylers": [{"color": "#354057"}]},
  {"featureType": "transit", "stylers": [{"visibility": "off"}]},
  {"featureType": "water", "elementType": "geometry", "stylers": [{"color": "#040912"}]},
  {"featureType": "water", "elementType": "labels.text.fill", "stylers": [{"color": "#41506B"}]}
]
''';

  /// Clean minimalist light navigation style with reduced POI noise for daylight riding.
  static const String cleanLight = '''
[
  {"elementType": "geometry", "stylers": [{"color": "#F3F4F7"}]},
  {"elementType": "labels.icon", "stylers": [{"visibility": "off"}]},
  {"elementType": "labels.text.fill", "stylers": [{"color": "#555E70"}]},
  {"elementType": "labels.text.stroke", "stylers": [{"color": "#FFFFFF"}]},
  {"featureType": "poi", "stylers": [{"visibility": "off"}]},
  {"featureType": "poi.park", "elementType": "geometry", "stylers": [{"visibility": "on"}, {"color": "#E2EFE6"}]},
  {"featureType": "road", "elementType": "geometry.fill", "stylers": [{"color": "#FFFFFF"}]},
  {"featureType": "road", "elementType": "geometry.stroke", "stylers": [{"color": "#DDE1E9"}]},
  {"featureType": "road.arterial", "elementType": "geometry.fill", "stylers": [{"color": "#FFFFFF"}]},
  {"featureType": "road.highway", "elementType": "geometry.fill", "stylers": [{"color": "#E6EAF2"}]},
  {"featureType": "road.highway", "elementType": "geometry.stroke", "stylers": [{"color": "#CFD6E3"}]},
  {"featureType": "transit", "stylers": [{"visibility": "off"}]},
  {"featureType": "water", "elementType": "geometry", "stylers": [{"color": "#D2E2F5"}]}
]
''';
}
