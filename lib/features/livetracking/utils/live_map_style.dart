/// Google Maps in a dark theme for Live Tracking: dark roads and water with
/// readable road names and landmark labels, so the blue route stands out.
const liveTrackingDarkMapStyle = '''
[
  {"elementType": "geometry", "stylers": [{"color": "#1d1f24"}]},
  {"elementType": "labels.text.fill", "stylers": [{"color": "#9aa0a8"}]},
  {"elementType": "labels.text.stroke", "stylers": [{"color": "#17181c"}]},
  {"featureType": "administrative", "elementType": "geometry.stroke",
    "stylers": [{"color": "#3a3d45"}]},
  {"featureType": "administrative.locality", "elementType": "labels.text.fill",
    "stylers": [{"color": "#d5d7db"}]},
  {"featureType": "poi", "elementType": "labels.text.fill",
    "stylers": [{"color": "#8a9099"}]},
  {"featureType": "poi", "elementType": "geometry",
    "stylers": [{"color": "#252830"}]},
  {"featureType": "poi.park", "elementType": "geometry",
    "stylers": [{"color": "#1b2a22"}]},
  {"featureType": "road", "elementType": "geometry",
    "stylers": [{"color": "#363a43"}]},
  {"featureType": "road", "elementType": "geometry.stroke",
    "stylers": [{"color": "#17181c"}]},
  {"featureType": "road", "elementType": "labels.text.fill",
    "stylers": [{"color": "#aab0b8"}]},
  {"featureType": "road.highway", "elementType": "geometry",
    "stylers": [{"color": "#4a4f5c"}]},
  {"featureType": "road.highway", "elementType": "labels.text.fill",
    "stylers": [{"color": "#c3c6cc"}]},
  {"featureType": "transit", "elementType": "geometry",
    "stylers": [{"color": "#2a2c33"}]},
  {"featureType": "water", "elementType": "geometry",
    "stylers": [{"color": "#0e1a2b"}]},
  {"featureType": "water", "elementType": "labels.text.fill",
    "stylers": [{"color": "#5f7a99"}]}
]
''';
