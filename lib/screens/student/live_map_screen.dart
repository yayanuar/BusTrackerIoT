import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../data/upm_routes.dart';
import '../../models/bus_route.dart';
import '../../widgets/live_bus_map.dart';

/// Full-screen live map with a route filter.
class LiveMapScreen extends StatefulWidget {
  const LiveMapScreen({
    super.key,
    this.followBusId,
    this.focusPoint,
    this.userLocation,
    this.initialRoute,
  });

  final String? followBusId;
  final LatLng? focusPoint;
  final LatLng? userLocation;
  final BusRoute? initialRoute;

  @override
  State<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends State<LiveMapScreen> {
  late BusRoute? _route = widget.initialRoute;

  @override
  Widget build(BuildContext context) {
    final c = settingsController;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Text(c.tr('home_live_bus_location')),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              children: [
                _chip(c.tr('map_all_routes'), null, AppColors.darkText),
                for (final r in UpmRoutes.all) _chip(r.shortName, r, r.color),
              ],
            ),
          ),
        ),
      ),
      body: LiveBusMap(
        route: _route,
        initialFollowBusId: widget.followBusId,
        focusPoint: widget.focusPoint,
        userLocation: widget.userLocation,
      ),
    );
  }

  Widget _chip(String label, BusRoute? route, Color color) {
    final selected = _route?.id == route?.id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        selectedColor: color.withValues(alpha: 0.15),
        side: BorderSide(color: selected ? color : const Color(0xFFE0E0E0)),
        labelStyle: TextStyle(
          color: selected ? color : AppColors.darkText,
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        ),
        onSelected: (_) => setState(() => _route = route),
      ),
    );
  }
}
