import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'package:map_forge/map_forge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:super_flutter/core/constants/asset_constants.dart';
import 'package:super_flutter/core/ui/theme/app_spacing.dart';
import 'package:super_flutter/core/utils/utils.dart';

import 'route_map_models.dart';

export 'route_map_models.dart';

typedef RouteMapPopupBuilder = Widget Function(
  BuildContext context,
  RouteMapLocation location,
  VoidCallback close,
);

class RouteMapView extends StatefulWidget {
  const RouteMapView({
    super.key,
    this.locations = const [],
    this.routes = const [],
    this.initialMode = RouteMapMode.twoD,
    this.markerColor = const Color(0xFF16A34A),
    this.styleAsset = AssetConstants.geoMapStyle,
    this.focusZoom = 15,
    this.showControls = true,
    this.showDirections = true,
    this.showUserLocation = false,
    this.onLocationTap,
    this.onRouteTap,
    this.onModeChanged,
    this.popupBuilder,
    this.initialSelectedId,
  });

  final List<RouteMapLocation> locations;
  final List<RouteMapRoute> routes;
  final RouteMapMode initialMode;
  final Color markerColor;
  final String styleAsset;
  final double focusZoom;
  final bool showControls;
  final bool showDirections;
  final bool showUserLocation;
  final ValueChanged<RouteMapLocation>? onLocationTap;
  final ValueChanged<RouteMapRoute>? onRouteTap;
  final ValueChanged<RouteMapMode>? onModeChanged;
  final RouteMapPopupBuilder? popupBuilder;
  final String? initialSelectedId;

  @override
  State<RouteMapView> createState() => _RouteMapViewState();
}

class _RouteMapViewState extends State<RouteMapView> {
  static const _feature = 'route_map';
  static const _pillarsId = 'route_map_pillars';
  static const _locationsId = 'route_map_locations';
  static const _selectedId = 'route_map_selected';
  static const _routePrefix = 'route_map_route_';
  static const _tilt3d = 60.0;
  static const _bearing3d = -20.0;
  static const _pillarHeightPx = 56.0;
  static const _pillarRadiusPx = 7.0;

  late final MapForgeController _map;
  late RouteMapMode _mode = widget.initialMode;
  String? _style;
  Object? _styleError;
  bool _ready = false;
  Size _size = Size.zero;
  RouteMapLocation? _selected;
  double? _pillarZoom;
  final Map<String, RouteMapRoute> _appliedRoutes = {};

  bool get _is3d => _mode == RouteMapMode.threeD;

  @override
  void initState() {
    super.initState();
    final first = _allPoints().firstOrNull;
    _map = MapForgeController(
      catalog: const _NoLayerCatalog(),
      initialState: MapViewState(
        center: first ?? const MapViewState().center,
        zoom: first == null ? 8 : widget.focusZoom - 4,
        tilt: _is3d ? _tilt3d : 0,
        bearing: _is3d ? _bearing3d : 0,
      ),
    );
    _map.addListener(_onCameraChanged);
    unawaited(_loadStyle());
  }

  @override
  void didUpdateWidget(covariant RouteMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_ready) return;
    if (!listEquals(oldWidget.locations, widget.locations)) {
      final selected = _selected;
      if (selected != null &&
          !widget.locations.any((location) => location.id == selected.id)) {
        _selected = null;
      }
      unawaited(_syncLocations());
    }
    if (!listEquals(oldWidget.routes, widget.routes)) {
      unawaited(_syncRoutes());
    }
  }

  @override
  void dispose() {
    _map.removeListener(_onCameraChanged);
    _map.dispose();
    super.dispose();
  }

  Future<void> _loadStyle() async {
    try {
      final style = await rootBundle.loadString(widget.styleAsset);
      if (!mounted) return;
      setState(() => _style = style);
    } catch (error) {
      if (!mounted) return;
      setState(() => _styleError = error);
    }
  }

  Future<void> _onMapReady() async {
    final color = _hex(widget.markerColor);
    await _map.ensureRuntimeLayer(
      LayerDefinition(
        id: _pillarsId,
        sourceId: _pillarsId,
        group: 'runtime',
        feature: _feature,
        kind: LayerKind.fillExtrusion,
        source: GeoJsonSource(data: _pillarsGeoJson()),
        fillExtrusionColor: color,
        fillExtrusionHeight: 1,
        fillExtrusionBase: 0,
        fillExtrusionOpacity: 0.9,
      ),
      visible: _is3d,
    );
    await _map.ensureRuntimeLayer(
      LayerDefinition(
        id: _selectedId,
        sourceId: _selectedId,
        group: 'runtime',
        feature: _feature,
        kind: LayerKind.circle,
        source: GeoJsonSource(data: _selectedGeoJson()),
        tappable: false,
        circleRadius: 16,
        circleColor: color,
        circleOpacity: 0.25,
        circleStrokeColor: color,
        circleStrokeWidth: 2,
      ),
    );
    await _map.ensureRuntimeLayer(
      LayerDefinition(
        id: _locationsId,
        sourceId: _locationsId,
        group: 'runtime',
        feature: _feature,
        kind: LayerKind.circle,
        source: GeoJsonSource(data: _locationsGeoJson()),
        circleRadius: 7,
        circleColor: color,
        circleStrokeColor: '#ffffff',
        circleStrokeWidth: 2.5,
      ),
    );
    await _syncRoutes();
    if (!mounted) return;
    _ready = true;
    await _syncPillars(force: true);
    for (final location in widget.locations) {
      if (location.id == widget.initialSelectedId) return select(location);
    }
    fitAll();
  }

  Future<void> _syncLocations() async {
    await _map.updateSourceData(_locationsId, _locationsGeoJson());
    await _map.updateSourceData(_selectedId, _selectedGeoJson());
    await _syncPillars(force: true);
    if (mounted) setState(() {});
  }

  Future<void> _syncRoutes() async {
    final next = {for (final route in widget.routes) route.id: route};
    for (final route in next.values) {
      final id = '$_routePrefix${route.id}';
      final data = _routeGeoJson(route);
      final casing = LayerDefinition(
        id: '${id}_casing',
        sourceId: id,
        group: 'runtime',
        feature: _feature,
        kind: LayerKind.line,
        source: GeoJsonSource(data: data),
        tappable: false,
        belowLayerId: _pillarsId,
        lineColor: '#ffffff',
        lineWidth: route.width + 3,
        lineOpacity: 0.9,
      );
      final line = LayerDefinition(
        id: id,
        sourceId: id,
        group: 'runtime',
        feature: _feature,
        kind: LayerKind.line,
        source: GeoJsonSource(data: data),
        tappable: widget.onRouteTap != null,
        belowLayerId: _pillarsId,
        lineColor: _hex(route.color),
        lineWidth: route.width,
        lineOpacity: 1,
      );
      final applied = _appliedRoutes[route.id];
      if (applied == null) {
        await _map.ensureRuntimeLayer(casing);
        await _map.ensureRuntimeLayer(line);
      } else {
        await _map.updateSourceData(id, data);
        if (applied.color != route.color || applied.width != route.width) {
          await _map.updateRuntimeLayer(casing);
          await _map.updateRuntimeLayer(line);
        }
        await _map.setRuntimeLayerVisible('${id}_casing', true);
        await _map.setRuntimeLayerVisible(id, true);
      }
      _appliedRoutes[route.id] = route;
    }
    for (final staleId in [
      for (final id in _appliedRoutes.keys)
        if (!next.containsKey(id)) id,
    ]) {
      final id = '$_routePrefix$staleId';
      await _map.updateSourceData(id, _emptyCollection);
      await _map.setRuntimeLayerVisible('${id}_casing', false);
      await _map.setRuntimeLayerVisible(id, false);
      _appliedRoutes.remove(staleId);
    }
  }

  // Pillars are sized in screen pixels, so they are rebuilt when the zoom settles.
  Future<void> _syncPillars({bool force = false}) async {
    if (!_ready || !_is3d) return;
    final zoom = _map.state.zoom;
    final last = _pillarZoom;
    if (!force && last != null && (zoom - last).abs() < 0.5) return;
    _pillarZoom = zoom;
    final metersPerPx = _metersPerPixel(_map.state.center.latitude, zoom);
    await _map.updateRuntimeLayer(
      LayerDefinition(
        id: _pillarsId,
        sourceId: _pillarsId,
        group: 'runtime',
        feature: _feature,
        kind: LayerKind.fillExtrusion,
        fillExtrusionColor: _hex(widget.markerColor),
        fillExtrusionHeight: _pillarHeightPx * metersPerPx,
        fillExtrusionBase: 0,
        fillExtrusionOpacity: 0.9,
      ),
    );
    await _map.updateSourceData(
      _pillarsId,
      _pillarsGeoJson(radiusMeters: _pillarRadiusPx * metersPerPx),
    );
  }

  void _onCameraChanged() => unawaited(_syncPillars());

  Future<void> setMode(RouteMapMode mode) async {
    if (mode == _mode) return;
    setState(() => _mode = mode);
    widget.onModeChanged?.call(mode);
    _map.control(tilt: _is3d ? _tilt3d : 0, bearing: _is3d ? _bearing3d : 0);
    await _map.setRuntimeLayerVisible(_pillarsId, _is3d);
    await _syncPillars(force: true);
  }

  void fitAll() {
    final points = _allPoints();
    if (points.isEmpty) return;
    final tilt = _is3d ? _tilt3d : 0.0;
    final bearing = _is3d ? _bearing3d : 0.0;
    if (points.length == 1) {
      _map.animateTo(
        target: points.first,
        zoom: widget.focusZoom,
        tilt: tilt,
        bearing: bearing,
      );
      return;
    }
    var south = points.first.latitude, north = south;
    var west = points.first.longitude, east = west;
    for (final point in points) {
      south = math.min(south, point.latitude);
      north = math.max(north, point.latitude);
      west = math.min(west, point.longitude);
      east = math.max(east, point.longitude);
    }
    _map.animateTo(
      target: MapPoint(
        latitude: (south + north) / 2,
        longitude: (west + east) / 2,
      ),
      zoom: _fitZoom(south, north, west, east),
      tilt: tilt,
      bearing: bearing,
    );
  }

  void select(RouteMapLocation location) {
    setState(() => _selected = location);
    unawaited(_map.updateSourceData(_selectedId, _selectedGeoJson()));
    _map.animateTo(
      target: location.point,
      zoom: math.max(_map.state.zoom, widget.focusZoom),
      tilt: _is3d ? _tilt3d : 0,
    );
    widget.onLocationTap?.call(location);
  }

  void clearSelection() {
    if (_selected == null) return;
    setState(() => _selected = null);
    unawaited(_map.updateSourceData(_selectedId, _emptyCollection));
  }

  void _onTap(MapTapResult result) {
    final feature = result.feature;
    if (feature == null) {
      clearSelection();
      return;
    }
    final id = '${feature.properties['id'] ?? ''}';
    if (feature.layerId == _locationsId || feature.layerId == _pillarsId) {
      for (final location in widget.locations) {
        if (location.id == id) return select(location);
      }
    }
    if (feature.layerId.startsWith(_routePrefix)) {
      for (final route in widget.routes) {
        if (route.id == id) return widget.onRouteTap?.call(route);
      }
    }
  }

  Future<void> _openDirections(RouteMapLocation location) async {
    final url =
        'https://www.google.com/maps/dir/?api=1&destination=${location.latitude},${location.longitude}';
    try {
      await Utils.launchUrl2(url: url);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open directions')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (_styleError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(PhosphorIconsRegular.warningCircle, size: 40),
            Gap.md,
            const Text('The map could not be loaded.'),
            Gap.md,
            FilledButton(
              onPressed: () {
                setState(() => _styleError = null);
                unawaited(_loadStyle());
              },
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    }
    if (_style == null) {
      return const Center(child: CircularProgressIndicator());
    }

    Widget control({
      required IconData icon,
      required VoidCallback onTap,
      String? label,
      bool active = false,
    }) {
      return Material(
        color: active ? colors.primary : colors.surface,
        elevation: 3,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: label != null
                  ? Text(
                      label,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: active ? colors.onPrimary : colors.onSurface,
                      ),
                    )
                  : Icon(
                      icon,
                      size: 20,
                      color: active ? colors.onPrimary : colors.onSurface,
                    ),
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        _size = constraints.biggest;
        return MapForgeView(
          controller: _map,
          styleString: _style!,
          myLocationEnabled: widget.showUserLocation,
          onMapReady: (_) => unawaited(_onMapReady()),
          onTap: _onTap,
          overlay: (context, map) {
            final selected = _selected;
            final showPopup = selected != null && _isCentered(selected.point);
            return Stack(
              children: [
                if (widget.showControls)
                  Positioned(
                    right: AppSpacing.md,
                    bottom: AppSpacing.xl,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: AppSpacing.sm,
                      children: [
                        control(
                          icon: PhosphorIconsBold.cube,
                          label: _is3d ? '2D' : '3D',
                          onTap: () => unawaited(
                            setMode(
                              _is3d ? RouteMapMode.twoD : RouteMapMode.threeD,
                            ),
                          ),
                        ),
                        control(
                          icon: PhosphorIconsBold.cornersOut,
                          onTap: fitAll,
                        ),
                        control(
                          icon: PhosphorIconsBold.plus,
                          onTap: () => map.control(zoom: map.state.zoom + 1),
                        ),
                        control(
                          icon: PhosphorIconsBold.minus,
                          onTap: () => map.control(zoom: map.state.zoom - 1),
                        ),
                      ],
                    ),
                  ),
                if (showPopup)
                  Positioned(
                    left: AppSpacing.lg,
                    right: AppSpacing.lg,
                    bottom:
                        constraints.maxHeight / 2 +
                        (_is3d ? _pillarHeightPx * 0.6 : 0) +
                        14,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        widget.popupBuilder?.call(
                              context,
                              selected,
                              clearSelection,
                            ) ??
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 320),
                              child: Material(
                                color: colors.surface,
                                elevation: 6,
                                borderRadius: BorderRadius.circular(14),
                                child: Padding(
                                  padding: AppSpacing.cardPadding,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(
                                              AppSpacing.sm,
                                            ),
                                            decoration: BoxDecoration(
                                              color: widget.markerColor
                                                  .withValues(alpha: 0.12),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Icon(
                                              PhosphorIconsFill.mapPin,
                                              color: widget.markerColor,
                                              size: 20,
                                            ),
                                          ),
                                          Gap.md,
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  selected.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .titleSmall
                                                      ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                ),
                                                if (selected.subtitle != null)
                                                  Text(
                                                    selected.subtitle!,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          color: colors
                                                              .onSurfaceVariant,
                                                        ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                          IconButton(
                                            visualDensity:
                                                VisualDensity.compact,
                                            icon: const Icon(
                                              PhosphorIconsRegular.x,
                                              size: 18,
                                            ),
                                            onPressed: clearSelection,
                                          ),
                                        ],
                                      ),
                                      if (widget.showDirections) ...[
                                        Gap.md,
                                        FilledButton.icon(
                                          icon: const Icon(
                                            PhosphorIconsBold.navigationArrow,
                                            size: 18,
                                          ),
                                          label: const Text('Directions'),
                                          onPressed: () => unawaited(
                                            _openDirections(selected),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        Transform.translate(
                          offset: const Offset(0, -7),
                          child: Transform.rotate(
                            angle: math.pi / 4,
                            child: Container(
                              width: 14,
                              height: 14,
                              color: colors.surface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  List<MapPoint> _allPoints() => [
    for (final location in widget.locations) location.point,
    for (final route in widget.routes) ...route.points,
  ];

  bool _isCentered(MapPoint point) {
    final center = _map.state.center;
    final metersPerPx = _metersPerPixel(center.latitude, _map.state.zoom);
    final dy = (point.latitude - center.latitude) * 111320;
    final dx =
        (point.longitude - center.longitude) *
        111320 *
        math.cos(center.latitude * math.pi / 180);
    return math.sqrt(dx * dx + dy * dy) / metersPerPx < 40;
  }

  double _fitZoom(double south, double north, double west, double east) {
    if (_size.isEmpty) return widget.focusZoom - 4;
    double mercatorY(double lat) {
      final rad = lat * math.pi / 180;
      return math.log(math.tan(math.pi / 4 + rad / 2));
    }

    final lngFraction = math.max((east - west).abs(), 1e-6) / 360;
    final latFraction =
        math.max((mercatorY(north) - mercatorY(south)).abs(), 1e-6) /
        (2 * math.pi);
    final zoomX = math.log(_size.width * 0.75 / 256 / lngFraction) / math.ln2;
    final zoomY = math.log(_size.height * 0.65 / 256 / latFraction) / math.ln2;
    return math.min(zoomX, zoomY).clamp(3.0, widget.focusZoom + 2);
  }

  static double _metersPerPixel(double latitude, double zoom) =>
      156543.03392 * math.cos(latitude * math.pi / 180) / math.pow(2, zoom);

  static String _hex(Color color) =>
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  Map<String, dynamic> _locationsGeoJson() => {
    'type': 'FeatureCollection',
    'features': [
      for (final location in widget.locations)
        {
          'type': 'Feature',
          'geometry': {
            'type': 'Point',
            'coordinates': [location.longitude, location.latitude],
          },
          'properties': {'id': location.id, 'name': location.name},
        },
    ],
  };

  Map<String, dynamic> _selectedGeoJson() {
    final selected = _selected;
    if (selected == null) return _emptyCollection;
    return {
      'type': 'FeatureCollection',
      'features': [
        {
          'type': 'Feature',
          'geometry': {
            'type': 'Point',
            'coordinates': [selected.longitude, selected.latitude],
          },
          'properties': {'id': selected.id},
        },
      ],
    };
  }

  Map<String, dynamic> _pillarsGeoJson({double radiusMeters = 20}) => {
    'type': 'FeatureCollection',
    'features': [
      for (final location in widget.locations)
        {
          'type': 'Feature',
          'geometry': {
            'type': 'Polygon',
            'coordinates': [
              [
                for (var i = 0; i <= 8; i++)
                  [
                    location.longitude +
                        radiusMeters *
                            math.cos(i * math.pi / 4) /
                            (111320 *
                                math.cos(location.latitude * math.pi / 180)),
                    location.latitude +
                        radiusMeters * math.sin(i * math.pi / 4) / 111320,
                  ],
              ],
            ],
          },
          'properties': {'id': location.id, 'name': location.name},
        },
    ],
  };

  Map<String, dynamic> _routeGeoJson(RouteMapRoute route) {
    if (route.points.length < 2) return _emptyCollection;
    return {
      'type': 'FeatureCollection',
      'features': [
        {
          'type': 'Feature',
          'geometry': {
            'type': 'LineString',
            'coordinates': [
              for (final point in route.points)
                [point.longitude, point.latitude],
            ],
          },
          'properties': {'id': route.id},
        },
      ],
    };
  }
}

class _NoLayerCatalog implements LayerCatalog {
  const _NoLayerCatalog();

  @override
  Future<List<LayerDefinition>> load() async => const [];
}

const _emptyCollection = <String, dynamic>{
  'type': 'FeatureCollection',
  'features': <dynamic>[],
};
