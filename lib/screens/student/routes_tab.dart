import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/settings/settings_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../data/upm_routes.dart';
import '../../data/upm_schedule.dart';
import '../../models/bus.dart';
import '../../models/bus_route.dart';
import '../../services/live_bus_repository.dart';
import '../../widgets/live_bus_map.dart';

/// Routes / Schedule / Map views.
class RoutesTab extends StatefulWidget {
  const RoutesTab({super.key});

  @override
  State<RoutesTab> createState() => RoutesTabState();
}

class RoutesTabState extends State<RoutesTab> {
  int _selectedView = 0; // 0 = Routes, 1 = Schedule, 2 = Map
  String? _expandedRoute;
  BusRoute _mapRoute = UpmRoutes.all.first;

  StreamSubscription<List<Bus>>? _sub;
  Map<String, int> _liveCountByRoute = const {};

  @override
  void initState() {
    super.initState();
    _sub = LiveBusRepository.instance.watch().listen((list) {
      final counts = <String, int>{};
      for (final b in list) {
        if (b.freshness() != BusFreshness.live) continue;
        counts[b.routeId] = (counts[b.routeId] ?? 0) + 1;
      }
      if (mounted) setState(() => _liveCountByRoute = counts);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  /// Used by the Home tab shortcuts.
  void show({int view = 0, String? routeId}) {
    setState(() {
      _selectedView = view;
      final r = routeId == null ? null : UpmRoutes.byId(routeId);
      if (r != null) _mapRoute = r;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settingsController,
      builder: (context, _) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: _segmented(),
        ),
        Expanded(
          child: switch (_selectedView) {
            0 => _buildRoutesView(),
            1 => _buildScheduleView(),
            _ => _buildMapView(),
          },
        ),
      ]),
    );
  }

  Widget _segmented() {
    final c = settingsController;
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: const Color(0xFFE4E4E4)),
      ),
      child: Row(children: [
        _viewButton(c.tr('routes_tab'), 0, Icons.alt_route),
        _viewButton(c.tr('routes_schedule'), 1, Icons.calendar_month_outlined),
        _viewButton(c.tr('routes_maps'), 2, Icons.map_outlined),
      ]),
    );
  }

  Widget _viewButton(String label, int index, IconData icon) {
    final selected = _selectedView == index;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: () => setState(() => _selectedView = index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.brand : Colors.transparent,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon,
                  size: 15, color: selected ? Colors.white : AppColors.greyText),
              const SizedBox(width: 4),
              Flexible(
                child: Text(label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: selected ? Colors.white : AppColors.greyText)),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  // ----------------------------------------------------------- routes view

  Widget _buildRoutesView() {
    final c = settingsController;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        Text(c.tr('routes_available'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Text(c.tr('routes_description'),
            style: const TextStyle(fontSize: 13, color: AppColors.greyText)),
        const SizedBox(height: 16),
        for (final r in UpmRoutes.all) _routeCard(r),
      ],
    );
  }

  Widget _routeCard(BusRoute route) {
    final c = settingsController;
    final expanded = _expandedRoute == route.id;
    final live = _liveCountByRoute[route.id] ?? 0;
    final stops = route.stops;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 45,
            height: 45,
            decoration: BoxDecoration(
              color: route.color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(Icons.directions_bus_rounded, color: route.color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(route.busNumber,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(route.title,
                  style: const TextStyle(fontSize: 12, color: AppColors.greyText)),
            ]),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: live > 0 ? AppColors.greenSurface : const Color(0xFFF2F2F2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              c.trf('routes_live_count', {'n': live}),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: live > 0 ? AppColors.green : AppColors.greyText,
              ),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: () =>
              setState(() => _expandedRoute = expanded ? null : route.id),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(children: [
              Icon(
                expanded
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.location_on_outlined,
                color: AppColors.brand,
                size: 19,
              ),
              const SizedBox(width: 7),
              Text(
                expanded
                    ? c.tr('routes_hide_stops')
                    : '${route.uniqueStops.length} ${c.tr('routes_stops')}',
                style: const TextStyle(fontSize: 12, color: AppColors.greyText),
              ),
              const Spacer(),
              Text(expanded ? c.tr('routes_close') : c.tr('routes_view'),
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.brand)),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11)),
            ),
            onPressed: () => show(view: 2, routeId: route.id),
            icon: const Icon(Icons.map_outlined, size: 17),
            label: Text(c.tr('routes_view_map')),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: !expanded
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.tr('routes_bus_stops'),
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      for (var i = 0; i < stops.length; i++)
                        _stopRow(stops[i].name, i, stops.length, route.color),
                    ],
                  ),
                ),
        ),
      ]),
    );
  }

  Widget _stopRow(String name, int index, int count, Color color) {
    final isEnd = index == 0 || index == count - 1;
    final isLast = index == count - 1;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        width: 30,
        child: Column(children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: isEnd ? color : Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2),
            ),
          ),
          if (!isLast)
            Container(width: 2, height: 30, color: color.withValues(alpha: 0.3)),
        ]),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 17),
          child: Text(
            isLast ? '$name (${settingsController.tr('routes_return')})' : name,
            style: TextStyle(
                fontSize: 13,
                fontWeight: isEnd ? FontWeight.w600 : FontWeight.normal),
          ),
        ),
      ),
    ]);
  }

  // --------------------------------------------------------- schedule view

  Widget _buildScheduleView() {
    final c = settingsController;
    final now = UpmSchedule.nowMyt();
    final weekend = UpmSchedule.isWeekend(now);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        Text(c.tr('routes_bus_schedule'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Text(c.tr('schedule_today_hint'),
            style: const TextStyle(fontSize: 12, color: AppColors.greyText)),
        for (final r in UpmRoutes.all) ...[
          const SizedBox(height: 18),
          _scheduleTable(
            r,
            UpmSchedule.byRoute[r.id]?.$1 ?? UpmSchedule.weekday,
            UpmSchedule.byRoute[r.id]?.$2 ?? UpmSchedule.weekend,
            now,
            weekend,
          ),
        ],
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.lightRed,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.info_outline, color: AppColors.brand),
            const SizedBox(width: 10),
            Expanded(
              child: Text(c.tr('routes_schedule_note'),
                  style: const TextStyle(fontSize: 12, height: 1.5)),
            ),
          ]),
        ),
      ],
    );
  }

  /// Index of the next (or currently running) departure for [times].
  int? _nextIndex(List<String> times, DateTime now) {
    final minutes = now.hour * 60 + now.minute;
    int parse(String hhmm) {
      final p = hhmm.trim().split(':');
      return int.parse(p[0]) * 60 + int.parse(p[1]);
    }

    for (var i = 0; i < times.length; i++) {
      final parts = times[i].split('-');
      final end = parse(parts.last);
      if (end >= minutes) return i;
    }
    return null;
  }

  Widget _scheduleTable(BusRoute route, List<String> weekday,
      List<String> weekendTimes, DateTime now, bool isWeekend) {
    final c = settingsController;
    final rows = weekday.length > weekendTimes.length
        ? weekday.length
        : weekendTimes.length;
    final todayCol = isWeekend ? 1 : 0;
    final next = _nextIndex(isWeekend ? weekendTimes : weekday, now);

    Widget header(String text, {String? sub, bool today = false}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(text,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.bold)),
            if (sub != null)
              Text(sub,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 9.5)),
            if (today)
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(c.tr('schedule_today'),
                    style: const TextStyle(
                        fontSize: 9,
                        color: AppColors.brand,
                        fontWeight: FontWeight.bold)),
              ),
          ]),
        );

    Widget cell(String time, int col, int row) {
      final isRange = time.contains('-');
      final isNext = col == todayCol && row == next;
      return Container(
        color: isNext
            ? AppColors.greenSurface
            : isRange
                ? AppColors.softRed
                : Colors.white,
        padding: const EdgeInsets.all(11),
        child: Text(
          time.isEmpty ? '—' : (isNext ? '▶ $time' : time),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isRange || isNext ? FontWeight.w700 : FontWeight.normal,
            color: isNext ? AppColors.green : AppColors.darkText,
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(Icons.circle, size: 10, color: route.color),
        const SizedBox(width: 6),
        Text(route.shortName,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ]),
      const SizedBox(height: 10),
      ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Table(
          border: TableBorder.all(color: const Color(0xFFDDDDDD), width: 1),
          children: [
            TableRow(
              decoration: const BoxDecoration(color: AppColors.brand),
              children: [
                header(c.tr('routes_monday_friday'), today: !isWeekend),
                header(c.tr('routes_saturday_sunday'),
                    sub: c.tr('routes_weekend_note'), today: isWeekend),
              ],
            ),
            for (var i = 0; i < rows; i++)
              TableRow(children: [
                cell(i < weekday.length ? weekday[i] : '', 0, i),
                cell(i < weekendTimes.length ? weekendTimes[i] : '', 1, i),
              ]),
          ],
        ),
      ),
    ]);
  }

  // -------------------------------------------------------------- map view

  Widget _buildMapView() {
    final c = settingsController;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE4E4E4)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _mapRoute.id,
              isExpanded: true,
              borderRadius: BorderRadius.circular(14),
              dropdownColor: Colors.white,
              icon: const Icon(Icons.keyboard_arrow_down_rounded,
                  color: AppColors.brand),
              items: [
                for (final r in UpmRoutes.all)
                  DropdownMenuItem(
                    value: r.id,
                    child: Row(children: [
                      Icon(Icons.directions_bus_rounded, color: r.color, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${r.shortName} · ${c.trf('routes_live_count', {'n': _liveCountByRoute[r.id] ?? 0})}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ]),
                  ),
              ],
              onChanged: (id) {
                final r = id == null ? null : UpmRoutes.byId(id);
                if (r != null) setState(() => _mapRoute = r);
              },
            ),
          ),
        ),
      ),
      Expanded(
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE0E0E0)),
          ),
          child: LiveBusMap(route: _mapRoute),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Text(c.tr('routes_map_note'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: AppColors.greyText)),
      ),
    ]);
  }
}
