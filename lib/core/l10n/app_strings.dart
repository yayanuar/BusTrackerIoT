/// Built-in translations (English + Bahasa Melayu).
/// Use `settingsController.tr('key')` or `trf('key', {'n': 5})` for
/// placeholders like {n}. Missing keys fall back to English, then the key.
class AppStrings {
  AppStrings._();

  static const List<String> supported = ['en', 'ms'];

  static String get(String languageCode, String key) =>
      _values[languageCode]?[key] ?? _en[key] ?? key;

  static const Map<String, Map<String, String>> _values = {'en': _en, 'ms': _ms};

  static const Map<String, String> _en = {
    // General
    'app_title': 'UPM Bus Tracking System',
    'app_subtitle': 'Smart Campus Bus Tracking System',
    'app_name': 'UPM Smart Bus',
    'back_to_start': 'Back to start screen',
    'retry': 'Retry',
    'view': 'View',
    'cancel': 'Cancel',
    'reset': 'Reset',
    'open_settings': 'Open settings',
    'invalid_email': 'Enter a valid email address.',
    'time_unknown': 'unknown',
    'time_just_now': 'just now',
    'time_seconds_ago': '{n}s ago',
    'time_minutes_ago': '{n} min ago',
    'time_hours_ago': '{n} h ago',
    'eta_min': '{n} min',
    'eta_min_long': 'Arrives in about {n} min',
    'eta_disclaimer': 'ETAs are estimates based on live GPS and may vary with traffic.',

    // Role selection
    'role_title': 'Bus Tracking System',
    'role_tagline': 'Move around campus with ease.',
    'role_student': 'Continue as Student',
    'role_student_sub': 'Track buses and explore routes',
    'role_not_student': 'NOT A STUDENT?',
    'role_driver': 'Driver',
    'role_driver_sub': 'Start your route',
    'role_admin': 'Administrator',
    'role_admin_sub': 'Manage fleet',
    'role_buses_running': 'Buses running now',
    'role_service_ended': 'Bus service ended',

    // Navigation
    'nav_home': 'Home',
    'nav_routes': 'Routes',
    'nav_announcements': 'Announcements',
    'nav_settings': 'Settings',

    // Home
    'home_destination_prompt': 'Where are you going?',
    'home_search_destination': 'Search a bus stop (e.g. FSKTM)',
    'home_suggested_journey': 'Suggested journey',
    'home_board_at': 'Board at',
    'home_walk_min': '{n} min walk',
    'home_recommended_bus': 'Recommended bus',
    'home_no_live_bus': 'no live bus yet, see timetable',
    'home_ride': 'Ride {n} stops (~{m} min)',
    'home_total_time': 'Estimated door-to-stop time: ~{n} min',
    'home_alternative': 'Alternative',
    'home_already_there': 'You are already at this stop',
    'home_routes_serving': 'Routes that stop at {stop}:',
    'home_no_route_for_stop': 'No route serves this stop.',
    'home_location_needed': 'Turn on location for a personalised suggestion.',
    'home_location_denied': 'Location is blocked. Enable it in settings.',
    'home_enable_location': 'Use my location',
    'home_nearest_bus': 'Nearest bus',
    'home_buses_running': '{n} bus(es) running now',
    'home_moving': 'Moving',
    'home_stopped': 'Stopped',
    'home_arrives_at': 'At {stop} ({n} min walk from you)',
    'home_bus_distance': 'Bus is {d} away',
    'home_passenger_occupancy': 'Passenger occupancy',
    'home_live_bus_location': 'Live bus location',
    'home_view_map': 'View map',
    'home_quick_access': 'Quick access',
    'home_all_routes': 'All routes',
    'home_nearby_stops': 'Nearby stops',
    'home_nearby_title': 'Bus stops near you',

    // Map
    'map_loading': 'Loading bus locations…',
    'map_error': 'Cannot load buses right now.',
    'map_no_buses': 'No buses are broadcasting right now.',
    'map_service_ended': 'Bus service has ended for today. See the timetable.',
    'map_following': 'Following {id}',
    'map_next_bus': 'Next bus: {id} in ~{n} min',
    'map_no_live_bus_for_stop': 'No live bus heading here right now',
    'map_zoom_in': 'Zoom in',
    'map_zoom_out': 'Zoom out',
    'map_fit_route': 'Show whole route',
    'map_my_location': 'My location',
    'map_all_routes': 'All routes',

    // Bus details
    'bus_live': 'Live',
    'bus_last_seen': 'Last seen',
    'bus_speed': 'Speed',
    'bus_crowd': 'Crowd',
    'bus_crowd_low': 'Low',
    'bus_crowd_moderate': 'Moderate',
    'bus_crowd_full': 'Full',
    'bus_demo': 'demo',
    'bus_updated': 'Updated',
    'bus_upcoming_stops': 'Upcoming stops',
    'bus_follow': 'Follow this bus on the map',
    'bus_off_route': 'This bus is currently away from its route line.',
    'bus_route_unassigned': 'Route not assigned',

    // Routes
    'routes_tab': 'Routes',
    'routes_schedule': 'Schedule',
    'routes_maps': 'Map',
    'routes_available': 'Available routes',
    'routes_description': 'UPM bus routes, stops and live buses',
    'routes_live_count': '{n} live',
    'routes_view': 'View',
    'routes_close': 'Close',
    'routes_hide_stops': 'Hide stops',
    'routes_stops': 'stops',
    'routes_bus_stops': 'Bus stops',
    'routes_return': 'return',
    'routes_view_map': 'View live map',
    'routes_bus_schedule': 'Bus Schedule',
    'routes_monday_friday': 'Monday - Friday',
    'routes_saturday_sunday': 'Saturday - Sunday',
    'routes_weekend_note': 'Weekend, Public Holiday,\nSemester Break',
    'routes_schedule_note':
        'Shaded times mean buses run continuously in that window. Actual times may vary; use the live map for real positions.',
    'routes_map_note': 'Live GPS positions. Tap a bus for ETAs or a stop for the next arrival.',
    'schedule_today': 'TODAY',
    'schedule_today_hint': 'The ▶ mark shows the next departure today (Malaysia time).',

    // Announcements
    'ann_title': 'Announcements',
    'ann_subtitle': 'Stay updated with the latest campus bus information.',
    'ann_unavailable': 'Announcements unavailable',
    'ann_unavailable_body': 'Unable to load announcements right now. Pull down to retry.',
    'ann_empty': 'No announcements yet',
    'ann_empty_body': 'New campus bus updates published by the administrator will appear here.',
    'ann_recent': 'Recently published',
    'ann_important': 'Important',
    'ann_new': 'New',

    // Settings
    'settings': 'Settings',
    'notifications': 'Notifications',
    'notifications_sub': 'Announcement alerts',
    'announcement_alerts': 'Announcement alerts',
    'announcement_alerts_sub':
        'Show a banner and badge when a new announcement is published while the app is open.',
    'notifications_note':
        'Push notifications when the app is closed are not available yet. Your choice is saved on this device.',
    'language': 'Language',
    'choose_language': 'Choose language',
    'lang_name_en': 'English',
    'lang_name_ms': 'Bahasa Melayu',
    'appearance': 'Appearance',
    'light_mode': 'Light mode',
    'light_mode_sub': 'Always use the light theme',
    'privacy_security': 'Privacy & Security',
    'privacy_security_sub': 'Privacy policy, permissions and data',
    'help_support': 'Help & Support',
    'help_support_sub': 'FAQ, guides and contact',
    'privacy_policy': 'Privacy Policy',
    'privacy_policy_sub': 'Draft version',
    'draft_banner':
        'DRAFT: This is a placeholder. It is not a final or legally reviewed policy.',
    'location_permission': 'Location permission',
    'location_text':
        'Optional. Used only on your device to find your nearest stop and bus. It is never uploaded. You can change this anytime in your device settings.',
    'open_settings_failed':
        "Could not open settings. Please open your phone's Settings and find UPM Smart Bus.",
    'data_privacy': 'Data & privacy',
    'data_item_prefs':
        'Preferences (language, alerts) are saved only on this device.',
    'data_item_location':
        'Your location (if allowed) stays on your device and is not stored or shared.',
    'data_item_bus':
        'Bus positions come from GPS on the bus (driver phone or tracker) and are visible to app users while the bus is on duty.',
    'data_item_account':
        'Students use an anonymous session; no name or matric number is collected.',
    'clear_prefs': 'Clear local preferences',
    'clear_prefs_sub': 'Reset alerts and language to their defaults.',
    'clear_confirm_title': 'Reset settings?',
    'clear_confirm_body':
        'This resets your alert and language preferences. Other app data is not deleted.',
    'clear_done': 'Settings have been reset.',
    'about_app': 'About the app',
    'version': 'Version',
    'version_unavailable': 'Not available',
    'about_desc':
        'UPM Smart Bus shows live UPM campus bus locations, arrival estimates, routes, stops and timetables.',

    // Privacy policy (draft)
    'pol_s1_t': 'Information the app uses',
    'pol_s1_b':
        'Bus route, stop and timetable data, live bus GPS positions, and your on-device preferences.',
    'pol_s2_t': 'Your location',
    'pol_s2_b':
        'If you allow it, your location is used on your device to find nearby stops and buses. It is not sent to our servers.',
    'pol_s3_t': 'Drivers and administrators',
    'pol_s3_b':
        'Staff sign in with university-issued accounts. A driver\'s phone location is shared only while a trip is active, and only for their assigned bus.',
    'pol_s4_t': 'Map service',
    'pol_s4_b':
        'Map tiles load from OpenStreetMap servers, which receive technical information such as your IP address. See the OpenStreetMap privacy policy.',
    'pol_s5_t': 'About this draft',
    'pol_s5_b':
        'This text is a placeholder written during development and must be reviewed by UPM before release.',

    // Help
    'how_to_use': 'How to use the app',
    'how_to_use_sub': 'Quick guide for new users',
    'faq': 'FAQ',
    'faq_sub': 'Answers to common questions',
    'report_problem': 'Report a problem',
    'report_problem_sub': 'Tell us about a bug or wrong information',
    'contact_support': 'Contact support',
    'contact_support_sub': 'Get in touch by email',
    'step1_t': 'Find your bus',
    'step1_b':
        'On Home, search your destination stop. The app suggests where to board, which bus to take and when it arrives.',
    'step2_t': 'Watch it live',
    'step2_b':
        'Open the live map. Tap a bus to see its next stops and ETAs, then tap "Follow" to keep the map centred on it.',
    'step3_t': 'Check the timetable',
    'step3_b':
        'Routes > Schedule shows departures; the ▶ mark is the next departure today.',
    'step4_t': 'Make it yours',
    'step4_b': 'In Settings choose your language and announcement alerts.',
    'faq_q1': 'Are the bus locations live?',
    'faq_a1':
        'Yes. Buses broadcast GPS while on duty. A grey bus means no update in the last 90 seconds; it disappears after 5 minutes without signal.',
    'faq_q2': 'How accurate are the ETAs?',
    'faq_a2':
        'They use the bus\'s live position and speed along the route plus stop time. Traffic and long stops can change them.',
    'faq_q3': 'Which routes are available?',
    'faq_a3': 'KPZ/KTAG and K12/K13/K14. See the Routes tab for all stops.',
    'faq_q4': 'When do the buses run?',
    'faq_a4':
        'Weekdays from 07:00, weekends from 07:30, last departure 23:00. See Routes > Schedule.',
    'faq_q5': 'Why does the app ask for my location?',
    'faq_a5':
        'Only to find your nearest stop and bus. It is optional and never leaves your phone.',
    'faq_q6': 'Is the crowd level real?',
    'faq_a6':
        'Not yet. Crowd levels marked "demo" are simulated until passenger counters are installed.',
    'report_intro':
        'Describe the problem and tap Send. Your email app opens with the message ready; nothing is sent until you press send there.',
    'report_category': 'What is the problem about?',
    'cat_wrong_info': 'Wrong route or stop information',
    'cat_schedule': 'Schedule error',
    'cat_map': 'Map or bus location issue',
    'cat_notif': 'Alert issue',
    'cat_bug': 'App bug or crash',
    'cat_other': 'Other',
    'report_desc': 'Describe the problem',
    'report_desc_hint': 'What happened? Which route or stop?',
    'report_desc_short': 'Please write at least 10 characters.',
    'report_contact': 'Your email (optional)',
    'report_send': 'Send report',
    'no_email_app':
        'No email app found. The message was copied so you can paste it into an email to',
    'support_not_configured':
        'The support email has not been set up yet. The report was copied to your clipboard.',
    'contact_intro':
        'Need help? Check the FAQ first. If you still need help, email us.',
    'email_support': 'Email support',
    'copy_email': 'Copy email address',
    'email_copied': 'Email address copied.',
    'support_subject': 'UPM Smart Bus support request',
  };

  static const Map<String, String> _ms = {
    // General
    'app_title': 'Sistem Penjejakan Bas UPM',
    'app_subtitle': 'Sistem Penjejakan Bas Kampus Pintar',
    'app_name': 'UPM Smart Bus',
    'back_to_start': 'Kembali ke skrin utama',
    'retry': 'Cuba lagi',
    'view': 'Lihat',
    'cancel': 'Batal',
    'reset': 'Tetapkan semula',
    'open_settings': 'Buka tetapan',
    'invalid_email': 'Masukkan alamat e-mel yang sah.',
    'time_unknown': 'tidak diketahui',
    'time_just_now': 'baru sahaja',
    'time_seconds_ago': '{n} saat lalu',
    'time_minutes_ago': '{n} minit lalu',
    'time_hours_ago': '{n} jam lalu',
    'eta_min': '{n} min',
    'eta_min_long': 'Tiba dalam kira-kira {n} minit',
    'eta_disclaimer':
        'Anggaran ketibaan berdasarkan GPS langsung dan mungkin berubah mengikut trafik.',

    // Role selection
    'role_title': 'Sistem Penjejakan Bas',
    'role_tagline': 'Bergerak di kampus dengan mudah.',
    'role_student': 'Teruskan sebagai Pelajar',
    'role_student_sub': 'Jejak bas dan terokai laluan',
    'role_not_student': 'BUKAN PELAJAR?',
    'role_driver': 'Pemandu',
    'role_driver_sub': 'Mulakan laluan anda',
    'role_admin': 'Pentadbir',
    'role_admin_sub': 'Urus armada',
    'role_buses_running': 'Bas sedang beroperasi',
    'role_service_ended': 'Perkhidmatan bas tamat',

    // Navigation
    'nav_home': 'Utama',
    'nav_routes': 'Laluan',
    'nav_announcements': 'Pengumuman',
    'nav_settings': 'Tetapan',

    // Home
    'home_destination_prompt': 'Ke mana anda ingin pergi?',
    'home_search_destination': 'Cari hentian bas (cth. FSKTM)',
    'home_suggested_journey': 'Cadangan perjalanan',
    'home_board_at': 'Naik di',
    'home_walk_min': '{n} minit berjalan',
    'home_recommended_bus': 'Bas yang disyorkan',
    'home_no_live_bus': 'tiada bas langsung lagi, rujuk jadual',
    'home_ride': 'Naik {n} hentian (~{m} minit)',
    'home_total_time': 'Anggaran masa perjalanan: ~{n} minit',
    'home_alternative': 'Alternatif',
    'home_already_there': 'Anda sudah berada di hentian ini',
    'home_routes_serving': 'Laluan yang berhenti di {stop}:',
    'home_no_route_for_stop': 'Tiada laluan melalui hentian ini.',
    'home_location_needed': 'Hidupkan lokasi untuk cadangan peribadi.',
    'home_location_denied': 'Lokasi disekat. Benarkan dalam tetapan.',
    'home_enable_location': 'Guna lokasi saya',
    'home_nearest_bus': 'Bas terdekat',
    'home_buses_running': '{n} bas sedang beroperasi',
    'home_moving': 'Bergerak',
    'home_stopped': 'Berhenti',
    'home_arrives_at': 'Di {stop} ({n} minit berjalan dari anda)',
    'home_bus_distance': 'Bas berada {d} dari anda',
    'home_passenger_occupancy': 'Bilangan penumpang',
    'home_live_bus_location': 'Lokasi bas langsung',
    'home_view_map': 'Lihat peta',
    'home_quick_access': 'Akses pantas',
    'home_all_routes': 'Semua laluan',
    'home_nearby_stops': 'Hentian berdekatan',
    'home_nearby_title': 'Hentian bas berhampiran anda',

    // Map
    'map_loading': 'Memuatkan lokasi bas…',
    'map_error': 'Tidak dapat memuatkan bas sekarang.',
    'map_no_buses': 'Tiada bas yang menghantar lokasi sekarang.',
    'map_service_ended': 'Perkhidmatan bas telah tamat hari ini. Rujuk jadual.',
    'map_following': 'Mengikut {id}',
    'map_next_bus': 'Bas seterusnya: {id} dalam ~{n} minit',
    'map_no_live_bus_for_stop': 'Tiada bas langsung menuju ke sini sekarang',
    'map_zoom_in': 'Zum masuk',
    'map_zoom_out': 'Zum keluar',
    'map_fit_route': 'Tunjuk seluruh laluan',
    'map_my_location': 'Lokasi saya',
    'map_all_routes': 'Semua laluan',

    // Bus details
    'bus_live': 'Langsung',
    'bus_last_seen': 'Terakhir dilihat',
    'bus_speed': 'Kelajuan',
    'bus_crowd': 'Kesesakan',
    'bus_crowd_low': 'Rendah',
    'bus_crowd_moderate': 'Sederhana',
    'bus_crowd_full': 'Penuh',
    'bus_demo': 'demo',
    'bus_updated': 'Dikemas kini',
    'bus_upcoming_stops': 'Hentian seterusnya',
    'bus_follow': 'Ikut bas ini pada peta',
    'bus_off_route': 'Bas ini sedang berada jauh dari garisan laluannya.',
    'bus_route_unassigned': 'Laluan belum ditetapkan',

    // Routes
    'routes_tab': 'Laluan',
    'routes_schedule': 'Jadual',
    'routes_maps': 'Peta',
    'routes_available': 'Laluan yang tersedia',
    'routes_description': 'Laluan bas UPM, hentian dan bas langsung',
    'routes_live_count': '{n} langsung',
    'routes_view': 'Lihat',
    'routes_close': 'Tutup',
    'routes_hide_stops': 'Sembunyikan hentian',
    'routes_stops': 'hentian',
    'routes_bus_stops': 'Hentian bas',
    'routes_return': 'kembali',
    'routes_view_map': 'Lihat peta langsung',
    'routes_bus_schedule': 'Jadual Bas',
    'routes_monday_friday': 'Isnin - Jumaat',
    'routes_saturday_sunday': 'Sabtu - Ahad',
    'routes_weekend_note': 'Hujung minggu, Cuti Umum,\nCuti Semester',
    'routes_schedule_note':
        'Waktu berlorek bermaksud bas beroperasi secara berterusan. Waktu sebenar mungkin berbeza; guna peta langsung untuk kedudukan sebenar.',
    'routes_map_note':
        'Kedudukan GPS langsung. Ketik bas untuk anggaran ketibaan atau hentian untuk bas seterusnya.',
    'schedule_today': 'HARI INI',
    'schedule_today_hint':
        'Tanda ▶ menunjukkan waktu bertolak seterusnya hari ini (waktu Malaysia).',

    // Announcements
    'ann_title': 'Pengumuman',
    'ann_subtitle': 'Dapatkan maklumat terkini bas kampus.',
    'ann_unavailable': 'Pengumuman tidak tersedia',
    'ann_unavailable_body':
        'Tidak dapat memuatkan pengumuman sekarang. Tarik ke bawah untuk cuba lagi.',
    'ann_empty': 'Belum ada pengumuman',
    'ann_empty_body':
        'Makluman bas kampus terkini daripada pentadbir akan dipaparkan di sini.',
    'ann_recent': 'Baru diterbitkan',
    'ann_important': 'Penting',
    'ann_new': 'Baharu',

    // Settings
    'settings': 'Tetapan',
    'notifications': 'Notifikasi',
    'notifications_sub': 'Makluman pengumuman',
    'announcement_alerts': 'Makluman pengumuman',
    'announcement_alerts_sub':
        'Papar sepanduk dan lencana apabila pengumuman baharu diterbitkan semasa aplikasi dibuka.',
    'notifications_note':
        'Notifikasi tolak semasa aplikasi ditutup belum tersedia. Pilihan anda disimpan pada peranti ini.',
    'language': 'Bahasa',
    'choose_language': 'Pilih bahasa',
    'lang_name_en': 'English',
    'lang_name_ms': 'Bahasa Melayu',
    'appearance': 'Paparan',
    'light_mode': 'Mod cerah',
    'light_mode_sub': 'Sentiasa guna tema cerah',
    'privacy_security': 'Privasi & Keselamatan',
    'privacy_security_sub': 'Dasar privasi, kebenaran dan data',
    'help_support': 'Bantuan & Sokongan',
    'help_support_sub': 'Soalan lazim, panduan dan hubungi kami',
    'privacy_policy': 'Dasar Privasi',
    'privacy_policy_sub': 'Versi draf',
    'draft_banner':
        'DRAF: Ini hanyalah ruang letak. Ia bukan dasar muktamad atau yang telah disemak dari segi undang-undang.',
    'location_permission': 'Kebenaran lokasi',
    'location_text':
        'Pilihan. Digunakan hanya pada peranti anda untuk mencari hentian dan bas terdekat. Ia tidak dimuat naik. Anda boleh menukarnya bila-bila masa dalam tetapan peranti.',
    'open_settings_failed':
        'Tidak dapat membuka tetapan. Sila buka Tetapan telefon anda dan cari UPM Smart Bus.',
    'data_privacy': 'Data & privasi',
    'data_item_prefs':
        'Keutamaan (bahasa, makluman) disimpan hanya pada peranti ini.',
    'data_item_location':
        'Lokasi anda (jika dibenarkan) kekal pada peranti anda dan tidak disimpan atau dikongsi.',
    'data_item_bus':
        'Kedudukan bas datang daripada GPS pada bas (telefon pemandu atau penjejak) dan boleh dilihat oleh pengguna semasa bas bertugas.',
    'data_item_account':
        'Pelajar menggunakan sesi tanpa nama; tiada nama atau nombor matrik dikumpul.',
    'clear_prefs': 'Kosongkan keutamaan setempat',
    'clear_prefs_sub': 'Tetapkan semula makluman dan bahasa kepada nilai lalai.',
    'clear_confirm_title': 'Tetapkan semula tetapan?',
    'clear_confirm_body':
        'Ini menetapkan semula keutamaan makluman dan bahasa. Data aplikasi lain tidak dipadam.',
    'clear_done': 'Tetapan telah ditetapkan semula.',
    'about_app': 'Perihal aplikasi',
    'version': 'Versi',
    'version_unavailable': 'Tidak tersedia',
    'about_desc':
        'UPM Smart Bus memaparkan lokasi bas kampus UPM secara langsung, anggaran ketibaan, laluan, hentian dan jadual.',

    // Privacy policy (draft)
    'pol_s1_t': 'Maklumat yang digunakan aplikasi',
    'pol_s1_b':
        'Data laluan, hentian dan jadual bas, kedudukan GPS bas secara langsung, dan keutamaan pada peranti anda.',
    'pol_s2_t': 'Lokasi anda',
    'pol_s2_b':
        'Jika dibenarkan, lokasi anda digunakan pada peranti untuk mencari hentian dan bas berdekatan. Ia tidak dihantar ke pelayan kami.',
    'pol_s3_t': 'Pemandu dan pentadbir',
    'pol_s3_b':
        'Kakitangan log masuk dengan akaun yang dikeluarkan universiti. Lokasi telefon pemandu dikongsi hanya semasa perjalanan aktif dan hanya untuk bas yang ditetapkan.',
    'pol_s4_t': 'Perkhidmatan peta',
    'pol_s4_b':
        'Jubin peta dimuatkan daripada pelayan OpenStreetMap yang menerima maklumat teknikal seperti alamat IP anda. Rujuk dasar privasi OpenStreetMap.',
    'pol_s5_t': 'Tentang draf ini',
    'pol_s5_b':
        'Teks ini ialah ruang letak semasa pembangunan dan mesti disemak oleh UPM sebelum dilancarkan.',

    // Help
    'how_to_use': 'Cara menggunakan aplikasi',
    'how_to_use_sub': 'Panduan ringkas untuk pengguna baharu',
    'faq': 'Soalan lazim',
    'faq_sub': 'Jawapan kepada soalan biasa',
    'report_problem': 'Laporkan masalah',
    'report_problem_sub': 'Beritahu kami tentang pepijat atau maklumat salah',
    'contact_support': 'Hubungi sokongan',
    'contact_support_sub': 'Hubungi kami melalui e-mel',
    'step1_t': 'Cari bas anda',
    'step1_b':
        'Di Utama, cari hentian destinasi. Aplikasi mencadangkan tempat naik, bas yang perlu dinaiki dan masa ketibaannya.',
    'step2_t': 'Lihat secara langsung',
    'step2_b':
        'Buka peta langsung. Ketik bas untuk melihat hentian seterusnya dan anggaran ketibaan, kemudian ketik "Ikut" supaya peta sentiasa memusatkan bas itu.',
    'step3_t': 'Semak jadual waktu',
    'step3_b':
        'Laluan > Jadual memaparkan waktu bertolak; tanda ▶ ialah waktu bertolak seterusnya hari ini.',
    'step4_t': 'Peribadikan aplikasi',
    'step4_b': 'Di Tetapan, pilih bahasa dan makluman pengumuman.',
    'faq_q1': 'Adakah lokasi bas secara langsung?',
    'faq_a1':
        'Ya. Bas menghantar GPS semasa bertugas. Bas kelabu bermaksud tiada kemas kini dalam 90 saat terakhir; ia hilang selepas 5 minit tanpa isyarat.',
    'faq_q2': 'Sejauh mana ketepatan anggaran ketibaan?',
    'faq_a2':
        'Ia menggunakan kedudukan dan kelajuan bas secara langsung di sepanjang laluan serta masa berhenti. Trafik boleh mengubahnya.',
    'faq_q3': 'Laluan apakah yang tersedia?',
    'faq_a3': 'KPZ/KTAG dan K12/K13/K14. Lihat tab Laluan untuk semua hentian.',
    'faq_q4': 'Bilakah bas beroperasi?',
    'faq_a4':
        'Hari bekerja dari 07:00, hujung minggu dari 07:30, bertolak terakhir 23:00. Lihat Laluan > Jadual.',
    'faq_q5': 'Mengapa aplikasi meminta lokasi saya?',
    'faq_a5':
        'Hanya untuk mencari hentian dan bas terdekat. Ia pilihan dan tidak keluar dari telefon anda.',
    'faq_q6': 'Adakah tahap kesesakan itu sebenar?',
    'faq_a6':
        'Belum. Tahap kesesakan bertanda "demo" ialah simulasi sehingga pengira penumpang dipasang.',
    'report_intro':
        'Terangkan masalah dan ketik Hantar. Aplikasi e-mel dibuka dengan mesej yang sedia; tiada apa dihantar sehingga anda menekan hantar.',
    'report_category': 'Masalah ini berkaitan apa?',
    'cat_wrong_info': 'Maklumat laluan atau hentian salah',
    'cat_schedule': 'Kesilapan jadual',
    'cat_map': 'Masalah peta atau lokasi bas',
    'cat_notif': 'Masalah makluman',
    'cat_bug': 'Pepijat atau aplikasi ranap',
    'cat_other': 'Lain-lain',
    'report_desc': 'Terangkan masalah',
    'report_desc_hint': 'Apa yang berlaku? Laluan atau hentian mana?',
    'report_desc_short': 'Sila tulis sekurang-kurangnya 10 aksara.',
    'report_contact': 'E-mel anda (pilihan)',
    'report_send': 'Hantar laporan',
    'no_email_app':
        'Tiada aplikasi e-mel ditemui. Mesej telah disalin, jadi anda boleh tampal ke dalam e-mel kepada',
    'support_not_configured':
        'E-mel sokongan belum ditetapkan. Laporan telah disalin ke papan keratan anda.',
    'contact_intro':
        'Perlukan bantuan? Semak Soalan lazim dahulu. Jika masih perlu, e-mel kami.',
    'email_support': 'E-mel sokongan',
    'copy_email': 'Salin alamat e-mel',
    'email_copied': 'Alamat e-mel disalin.',
    'support_subject': 'Permintaan sokongan UPM Smart Bus',
  };
}
