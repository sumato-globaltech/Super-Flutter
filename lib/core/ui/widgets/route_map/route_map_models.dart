import 'package:equatable/equatable.dart';
import 'package:map_forge/map_forge.dart';
import 'package:material_ui/material_ui.dart';

enum RouteMapMode { twoD, threeD }

class RouteMapLocation extends Equatable {
  const RouteMapLocation({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.subtitle,
    this.data,
  });

  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final String? subtitle;
  final Object? data;

  MapPoint get point => MapPoint(latitude: latitude, longitude: longitude);

  @override
  List<Object?> get props => [id, name, latitude, longitude, subtitle, data];
}

class RouteMapRoute extends Equatable {
  const RouteMapRoute({
    required this.id,
    required this.points,
    this.color = const Color(0xFF2563EB),
    this.width = 5,
  });

  // Decodes a Google encoded polyline; use precision 6 for OSRM/Valhalla polyline6.
  factory RouteMapRoute.encoded({
    required String id,
    required String polyline,
    int precision = 5,
    Color color = const Color(0xFF2563EB),
    double width = 5,
  }) {
    return RouteMapRoute(
      id: id,
      points: decodePolyline(polyline, precision: precision),
      color: color,
      width: width,
    );
  }

  final String id;
  final List<MapPoint> points;
  final Color color;
  final double width;

  @override
  List<Object?> get props => [id, points, color, width];
}

List<MapPoint> decodePolyline(String encoded, {int precision = 5}) {
  final factor = precision == 6 ? 1e6 : 1e5;
  final points = <MapPoint>[];
  var index = 0;
  var lat = 0;
  var lng = 0;

  int next() {
    var result = 0;
    var shift = 0;
    int byte;
    do {
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20 && index < encoded.length);
    return (result & 1) != 0 ? ~(result >> 1) : result >> 1;
  }

  while (index < encoded.length) {
    lat += next();
    if (index >= encoded.length) break;
    lng += next();
    points.add(MapPoint(latitude: lat / factor, longitude: lng / factor));
  }
  return points;
}

class RouteMapArgs extends Equatable {
  const RouteMapArgs({
    required this.title,
    this.subtitle,
    this.locations = const [],
    this.routes = const [],
    this.initialMode = RouteMapMode.twoD,
    this.selectedLocationId,
  });

  final String title;
  final String? subtitle;
  final List<RouteMapLocation> locations;
  final List<RouteMapRoute> routes;
  final RouteMapMode initialMode;
  final String? selectedLocationId;

  @override
  List<Object?> get props => [
    title,
    subtitle,
    locations,
    routes,
    initialMode,
    selectedLocationId,
  ];
}
