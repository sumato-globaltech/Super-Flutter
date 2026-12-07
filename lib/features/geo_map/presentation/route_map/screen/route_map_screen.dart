import 'package:material_ui/material_ui.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:super_flutter/core/ui/widgets/app_empty_view.dart';
import 'package:super_flutter/core/ui/widgets/app_top_bar.dart';
import 'package:super_flutter/core/ui/widgets/route_map/route_map_view.dart';

class RouteMapScreen extends StatelessWidget {
  const RouteMapScreen({super.key, this.args});

  final RouteMapArgs? args;

  @override
  Widget build(BuildContext context) {
    final args = this.args;
    return Scaffold(
      appBar: AppTopBar(title: args?.title ?? 'Map', subtitle: args?.subtitle),
      body: args == null || (args.locations.isEmpty && args.routes.isEmpty)
          ? const AppEmptyView(
              title: 'Nothing to show',
              message: 'No locations or routes were provided.',
              icon: PhosphorIconsRegular.mapTrifold,
            )
          : RouteMapView(
              locations: args.locations,
              routes: args.routes,
              initialMode: args.initialMode,
              initialSelectedId: args.selectedLocationId,
            ),
    );
  }
}
