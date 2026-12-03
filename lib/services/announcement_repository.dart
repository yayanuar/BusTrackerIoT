import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    required this.message,
    required this.isImportant,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String message;
  final bool isImportant;
  final DateTime? createdAt;

  int get createdAtMs => createdAt?.millisecondsSinceEpoch ?? 0;

  factory Announcement.fromMap(String id, Map<String, dynamic> m) {
    final ts = m['createdAt'];
    return Announcement(
      id: id,
      title: (m['title'] ?? 'Announcement').toString(),
      message: (m['message'] ?? '').toString(),
      isImportant: m['isImportant'] == true,
      createdAt: ts is Timestamp ? ts.toDate() : null,
    );
  }
}

/// Shared, cached stream of published announcements (newest first).
class AnnouncementRepository {
  AnnouncementRepository._();
  static final AnnouncementRepository instance = AnnouncementRepository._();

  late final StreamController<List<Announcement>> _controller =
      StreamController<List<Announcement>>.broadcast(
    onListen: _start,
    onCancel: _stop,
  );
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;

  List<Announcement>? _latest;
  List<Announcement>? get latest => _latest;

  Stream<List<Announcement>> watch() async* {
    if (_latest != null) yield _latest!;
    yield* _controller.stream;
  }

  void retry() {
    _stop();
    if (_controller.hasListener) _start();
  }

  void _start() {
    _sub ??= FirebaseFirestore.instance
        .collection('announcements')
        .where('status', isEqualTo: 'published')
        .snapshots()
        .listen((snap) {
      final list = [
        for (final d in snap.docs) Announcement.fromMap(d.id, d.data()),
      ]..sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
      _latest = list;
      _controller.add(list);
    }, onError: (Object e) {
      _controller.addError(e);
      _sub = null; // allow retry()
    });
  }

  void _stop() {
    _sub?.cancel();
    _sub = null;
  }
}
