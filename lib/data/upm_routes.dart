import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../models/bus_route.dart';

/// UPM Serdang campus routes. Single source of truth for the student app,
/// the driver route picker and ETA calculations.
/// Fine-tune coordinates here (they are approximate).
class UpmRoutes {
  UpmRoutes._();

  static const kpzKtag = 'kpz_ktag';
  static const k12k13k14 = 'k12_k13_k14';

  static const _ibs = BusStop('ibs', 'Hentian IBS', LatLng(2.99950, 101.71700));
  static const _fbmk = BusStop('fbmk', 'Hentian FBMK', LatLng(3.00100, 101.71450));
  static const _fsktm =
      BusStop('fsktm', 'Hentian FSKTM', LatLng(3.00250, 101.71250));
  static const _fakultiSains = BusStop(
      'fakulti_sains', 'Hentian Fakulti Sains', LatLng(3.00150, 101.71000));
  static const _psas = BusStop('psas', 'Hentian PSAS', LatLng(2.99950, 101.70950));
  static const _fstm = BusStop('fstm', 'Hentian FSTM', LatLng(2.99800, 101.71150));
  static const _dewanBesar =
      BusStop('dewan_besar', 'Hentian Dewan Besar', LatLng(2.99700, 101.71400));
  static const _putraFoodCourt = BusStop(
      'putra_food_court', 'Putra Food Court', LatLng(2.99650, 101.71750));
  static const _ktag = BusStop('ktag', 'Hentian KTAG', LatLng(2.99800, 101.71950));
  static const _serumpun =
      BusStop('serumpun', 'Hentian Serumpun', LatLng(2.99500, 101.71600));

  static const List<BusRoute> all = [
    BusRoute(
      id: kpzKtag,
      busNumber: 'KPZ/KTAG',
      title: 'KPZ/KTAG to Academic Area',
      shortName: 'KPZ/KTAG',
      color: Color(0xFFCA0026),
      stops: [
        _putraFoodCourt,
        _ktag,
        _ibs,
        _fbmk,
        _fsktm,
        _fakultiSains,
        _psas,
        _fstm,
        _dewanBesar,
        _putraFoodCourt, // return
      ],
    ),
    BusRoute(
      id: k12k13k14,
      busNumber: 'BUS K12 - K13 - K14',
      title: 'K12/K14 to Academic Area',
      shortName: 'K12/K13/K14',
      color: Color(0xFF1565C0),
      stops: [
        _serumpun,
        _ibs,
        _fbmk,
        _fsktm,
        _fakultiSains,
        _psas,
        _fstm,
        _dewanBesar,
        _serumpun, // return
      ],
    ),
  ];

  static BusRoute? byId(String id) {
    for (final r in all) {
      if (r.id == id) return r;
    }
    return null;
  }

  /// Every distinct stop, alphabetically (for search).
  static List<BusStop> get allStops {
    final map = <String, BusStop>{};
    for (final r in all) {
      for (final s in r.stops) {
        map[s.id] = s;
      }
    }
    final list = map.values.toList()..sort((a, b) => a.name.compareTo(b.name));
    return list;
  }

  static List<BusRoute> routesServing(String stopId) =>
      [for (final r in all) if (r.servesStop(stopId)) r];

  static const LatLng campusCenter = LatLng(2.99950, 101.71400);
}
