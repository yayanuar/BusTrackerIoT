/// Roles stored in Firestore `users/{uid}.role`.
/// Students use anonymous auth and have no users document.
enum UserRole { superAdmin, admin, driver, unknown }

UserRole parseRole(Object? raw) {
  switch (raw) {
    case 'super_admin':
      return UserRole.superAdmin;
    case 'admin':
      return UserRole.admin;
    case 'driver':
      return UserRole.driver;
    default:
      return UserRole.unknown;
  }
}

String roleToString(UserRole role) {
  switch (role) {
    case UserRole.superAdmin:
      return 'super_admin';
    case UserRole.admin:
      return 'admin';
    case UserRole.driver:
      return 'driver';
    case UserRole.unknown:
      return 'unknown';
  }
}

class AppUser {
  const AppUser({
    required this.uid,
    required this.role,
    required this.active,
    required this.name,
    required this.email,
    this.phone = '',
    this.driverId = '',
    this.busId = '',
  });

  final String uid;
  final UserRole role;
  final bool active;
  final String name;
  final String email;
  final String phone;
  final String driverId;
  final String busId;

  bool get isStaffAdmin =>
      active && (role == UserRole.admin || role == UserRole.superAdmin);
  bool get isSuperAdmin => active && role == UserRole.superAdmin;
  bool get isDriver => active && role == UserRole.driver;

  String get displayName => name.trim().isNotEmpty ? name.trim() : email;

  factory AppUser.fromMap(String uid, Map<String, dynamic> m) => AppUser(
        uid: uid,
        role: parseRole(m['role']),
        active: m['active'] == true,
        name: (m['name'] ?? '').toString(),
        email: (m['email'] ?? '').toString(),
        phone: (m['phone'] ?? '').toString(),
        driverId: (m['driverId'] ?? '').toString(),
        busId: (m['busId'] ?? '').toString(),
      );
}
