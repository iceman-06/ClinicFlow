import 'package:clinicflow/models/palette.dart';
import 'package:clinicflow/models/translation.dart';

enum UserRole { patient, staff, admin }

DateTime _parseDateTime(dynamic value, {DateTime? fallback}) {
  if (value == null) return fallback ?? DateTime.now();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value) ?? (fallback ?? DateTime.now());
  try {
    // Handles Firestore Timestamp without importing cloud_firestore in models
    return (value as dynamic).toDate() as DateTime;
  } catch (_) {
    return fallback ?? DateTime.now();
  }
}

class BookedSlot {
  final String id;
  final String clinicId;
  final DateTime dateTime;
  final Duration duration;

  BookedSlot({
    required this.id,
    this.clinicId = '',
    required this.dateTime,
    required this.duration,
  });

  Duration get effectiveDuration => duration.inMinutes > 0 ? duration : const Duration(minutes: 60);

  DateTime get endTime => dateTime.add(effectiveDuration);

  bool overlaps(DateTime slotStart, Duration slotDuration) {
    final slotEnd = slotStart.add(slotDuration);
    return dateTime.isBefore(slotEnd) && endTime.isAfter(slotStart);
  }

  factory BookedSlot.fromMap(Map<String, dynamic> map, {String? docId}) {
    return BookedSlot(
      id: docId ?? map['appointmentId'] ?? '',
      clinicId: map['clinicId'] ?? '',
      dateTime: _parseDateTime(map['dateTime']),
      duration: Duration(minutes: (map['duration'] as num?)?.toInt() ?? 30),
    );
  }
}

class UserProfile {
  String id;
  String accountId;
  String name;
  String clientId;
  DateTime dob;
  String phone;
  String primaryPhone;
  String notes;
  bool isAccountHolder;
  String upcomingBooking;
  String bookingSubInfo;
  String lastVisit;
  List<String> clinicIds;

  UserProfile({
    required this.id,
    this.accountId = '',
    required this.name,
    required this.clientId,
    required this.dob,
    required this.phone,
    required this.primaryPhone,
    this.notes = '',
    this.isAccountHolder = false,
    this.upcomingBooking = 'No upcoming booking',
    this.bookingSubInfo = '',
    this.lastVisit = '',
    List<String>? clinicIds,
  }) : clinicIds = clinicIds ?? [] {
    UserProfile.onCreated?.call(this);
  }

  bool hasClinic(String clinicId) => clinicIds.contains(clinicId);

  static void Function(UserProfile)? onCreated;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'accountId': accountId,
      'name': name,
      'clientId': clientId,
      'dob': dob.toIso8601String(),
      'phone': phone,
      'primaryPhone': primaryPhone,
      'notes': notes,
      'isAccountHolder': isAccountHolder,
      'upcomingBooking': upcomingBooking,
      'bookingSubInfo': bookingSubInfo,
      'lastVisit': lastVisit,
      'clinicIds': clinicIds,
    };
  }

  factory UserProfile.fromMap(Map<String, dynamic> map, {String? docId, String? parentAccountId}) {
    return UserProfile(
      id: docId ?? map['id'] ?? '',
      accountId: parentAccountId ?? map['accountId'] ?? '',
      name: map['name'] ?? '',
      clientId: map['clientId'] ?? docId ?? '',
      dob: _parseDateTime(map['dob'], fallback: DateTime(1990, 1, 1)),
      phone: map['phone'] ?? '',
      primaryPhone: map['primaryPhone'] ?? '',
      notes: map['notes'] ?? '',
      isAccountHolder: map['isAccountHolder'] ?? false,
      upcomingBooking: map['upcomingBooking'] ?? 'No upcoming booking',
      bookingSubInfo: map['bookingSubInfo'] ?? '',
      lastVisit: map['lastVisit'] ?? '',
      clinicIds: (map['clinicIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
    );
  }

  static UserProfile? retrieve(String profileId, List<UserProfile> list) {
    try {
      return list.firstWhere((p) => p.id == profileId);
    } catch (_) {
      return null;
    }
  }

  bool get isAdult {
    final today = DateTime.now();
    var age = today.year - dob.year;
    if (today.month < dob.month || (today.month == dob.month && today.day < dob.day)) age--;
    return age >= 18;
  }

  String get formattedDob {
    return currentAccount.t('dob_short', replacements: ['${dob.day} ${_getMonthName(dob.month)} ${dob.year}']);
  }

  String _getMonthName(int month) {
    const keys = [
      'jan', 'feb', 'mar', 'apr', 'may', 'jun',
      'jul', 'aug', 'sep', 'oct', 'nov', 'dec'
    ];
    return currentAccount.t(keys[month - 1]);
  }
}

class Appointment {
  String id;
  String accountId;
  String profileId;
  String clinicId;
  String clientName;
  DateTime dateTime;
  Duration duration;
  String description;
  String reason;
  String status;
  String notes;
  bool virtualCheckInEnabled;

  Appointment({
    required this.id,
    this.accountId = '',
    this.profileId = '',
    this.clinicId = '',
    required this.clientName,
    required this.dateTime,
    required this.duration,
    required this.description,
    this.reason = '',
    required this.status,
    this.notes = '',
    this.virtualCheckInEnabled = true,
  }) {
    Appointment.onCreated?.call(this);
  }

  static void Function(Appointment)? onCreated;

  bool get isDurationUnknown => duration.inMinutes <= 0;

  DateTime get endDateTime => dateTime.add(isDurationUnknown ? const Duration(minutes: 60) : duration);

  String get formattedDuration =>
      isDurationUnknown ? currentAccount.t('unknown_length') : '${duration.inMinutes} min';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'accountId': accountId,
      'profileId': profileId,
      'clinicId': clinicId,
      'clientName': clientName,
      'dateTime': dateTime.toIso8601String(),
      'duration': duration.inMinutes,
      'description': description,
      'reason': reason,
      'status': status,
      'notes': notes,
      'virtualCheckInEnabled': virtualCheckInEnabled,
    };
  }

  factory Appointment.fromMap(Map<String, dynamic> map, {String? docId}) {
    return Appointment(
      id: docId ?? map['id'] ?? '',
      accountId: map['accountId'] ?? '',
      profileId: map['profileId'] ?? '',
      clinicId: map['clinicId'] ?? '',
      clientName: map['clientName'] ?? '',
      dateTime: _parseDateTime(map['dateTime']),
      duration: Duration(minutes: (map['duration'] as num?)?.toInt() ?? 30),
      description: map['description'] ?? '',
      reason: map['reason'] ?? '',
      status: map['status'] ?? 'Upcoming',
      notes: map['notes'] ?? '',
      virtualCheckInEnabled: map['virtualCheckInEnabled'] ?? true,
    );
  }

  static Appointment? retrieve(String id, List<Appointment> list) {
    try {
      return list.firstWhere((a) => a.id == id);
    } catch (_) {
      return null;
    }
  }

  static Map<String, int> getStatusCounts(List<Appointment> list) {
    final counts = <String, int>{'Done': 0, 'In progress': 0, 'Checked in': 0, 'No-show': 0, 'Expected': 0};
    for (var a in list) {
      counts[a.status] = (counts[a.status] ?? 0) + 1;
    }
    return counts;
  }
}

class Announcement {
  String id;
  String title;
  String description;
  String type;
  bool isVisible;
  DateTime createdAt;

  Announcement({
    required this.id,
    required this.title,
    required this.description,
    this.type = 'info',
    this.isVisible = true,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'type': type,
      'isVisible': isVisible,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Announcement.fromMap(Map<String, dynamic> map, {String? docId}) {
    return Announcement(
      id: docId ?? map['id'] ?? '',
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      type: map['type'] ?? 'info',
      isVisible: map['isVisible'] ?? true,
      createdAt: _parseDateTime(map['createdAt']),
    );
  }
}

class WaitlistEntry {
  String id;
  String accountId;
  String profileId;
  String clinicId;
  String clientName;
  DateTime preferredDateTime;
  String appointmentType;
  int durationMinutes;
  String status;
  DateTime createdAt;

  WaitlistEntry({
    required this.id,
    required this.accountId,
    required this.profileId,
    this.clinicId = '',
    required this.clientName,
    required this.preferredDateTime,
    this.appointmentType = 'Follow-up',
    this.durationMinutes = 30,
    this.status = 'waiting',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'accountId': accountId,
      'profileId': profileId,
      'clinicId': clinicId,
      'clientName': clientName,
      'preferredDateTime': preferredDateTime.toIso8601String(),
      'appointmentType': appointmentType,
      'durationMinutes': durationMinutes,
      'status': status,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory WaitlistEntry.fromMap(Map<String, dynamic> map, {String? docId}) {
    return WaitlistEntry(
      id: docId ?? map['id'] ?? '',
      accountId: map['accountId'] ?? '',
      profileId: map['profileId'] ?? '',
      clinicId: map['clinicId'] ?? '',
      clientName: map['clientName'] ?? '',
      preferredDateTime: _parseDateTime(map['preferredDateTime']),
      appointmentType: map['appointmentType'] ?? 'Follow-up',
      durationMinutes: (map['durationMinutes'] as num?)?.toInt() ?? 30,
      status: map['status'] ?? 'waiting',
      createdAt: _parseDateTime(map['createdAt']),
    );
  }
}

class ClinicOpening {
  String id;
  String clinicId;
  DateTime dateTime;
  int durationMinutes;
  DateTime createdAt;

  ClinicOpening({
    required this.id,
    this.clinicId = '',
    required this.dateTime,
    this.durationMinutes = 30,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'clinicId': clinicId,
      'dateTime': dateTime.toIso8601String(),
      'durationMinutes': durationMinutes,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory ClinicOpening.fromMap(Map<String, dynamic> map, {String? docId}) {
    return ClinicOpening(
      id: docId ?? map['id'] ?? '',
      clinicId: map['clinicId'] ?? '',
      dateTime: _parseDateTime(map['dateTime']),
      durationMinutes: (map['durationMinutes'] as num?)?.toInt() ?? 30,
      createdAt: _parseDateTime(map['createdAt']),
    );
  }
}

class Account {
  String id;
  String name;
  String primaryEmail;
  String primaryPhone;
  DateTime dateOfBirth;
  UserRole role;
  String clinicId;

  List<UserProfile> profiles;
  String activeProfileId;

  String theme;
  bool emailReminders;
  bool smsReminders;
  bool virtualCheckInEnabled;
  bool staffNotifications;
  bool automatedCheckInPrompts;
  bool use24HourTime;
  String privacyStatusText;
  AppLanguage language;
  bool dyslexiaFriendly;

  Account({
    required this.id,
    required this.name,
    required this.primaryEmail,
    required this.primaryPhone,
    required this.dateOfBirth,
    this.role = UserRole.patient,
    this.clinicId = '',
    required this.profiles,
    required this.activeProfileId,
    this.theme = 'Coastal',
    this.emailReminders = true,
    this.smsReminders = true,
    this.virtualCheckInEnabled = true,
    this.staffNotifications = true,
    this.automatedCheckInPrompts = true,
    this.use24HourTime = true,
    this.privacyStatusText = 'Review',
    this.language = AppLanguage.english,
    this.dyslexiaFriendly = false,
  }) {
    Account.onCreated?.call(this);
  }

  static void Function(Account)? onCreated;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'primaryEmail': primaryEmail,
      'primaryPhone': primaryPhone,
      'dateOfBirth': dateOfBirth.toIso8601String(),
      'role': role.name,
      'clinicId': clinicId,
      'activeProfileId': activeProfileId,
      'theme': theme,
      'emailReminders': emailReminders,
      'smsReminders': smsReminders,
      'virtualCheckInEnabled': virtualCheckInEnabled,
      'staffNotifications': staffNotifications,
      'automatedCheckInPrompts': automatedCheckInPrompts,
      'use24HourTime': use24HourTime,
      'privacyStatusText': privacyStatusText,
      'language': language.name,
      'dyslexiaFriendly': dyslexiaFriendly,
    };
  }

  factory Account.fromMap(Map<String, dynamic> map, {List<UserProfile>? profiles}) {
    final loadedProfiles = profiles ?? <UserProfile>[];
    return Account(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      primaryEmail: map['primaryEmail'] ?? '',
      primaryPhone: map['primaryPhone'] ?? '',
      dateOfBirth: _parseDateTime(map['dateOfBirth'], fallback: DateTime(1990, 1, 1)),
      role: map['role'] == 'admin' ? UserRole.admin : (map['role'] == 'staff' ? UserRole.staff : UserRole.patient),
      clinicId: map['clinicId'] ?? '',
      profiles: loadedProfiles,
      activeProfileId: map['activeProfileId'] ?? (loadedProfiles.isNotEmpty ? loadedProfiles.first.id : ''),
      theme: map['theme'] ?? 'Coastal',
      emailReminders: map['emailReminders'] ?? true,
      smsReminders: map['smsReminders'] ?? true,
      virtualCheckInEnabled: map['virtualCheckInEnabled'] ?? true,
      staffNotifications: map['staffNotifications'] ?? true,
      automatedCheckInPrompts: map['automatedCheckInPrompts'] ?? true,
      use24HourTime: map['use24HourTime'] ?? true,
      privacyStatusText: map['privacyStatusText'] ?? 'Review',
      language: map['language'] == 'french' ? AppLanguage.french : AppLanguage.english,
      dyslexiaFriendly: map['dyslexiaFriendly'] ?? false,
    );
  }

  static Account? retrieve(String accountId, List<Account> list) {
    try {
      return list.firstWhere((a) => a.id == accountId);
    } catch (_) {
      return null;
    }
  }

  bool get isAdmin => role == UserRole.admin;

  bool get isStaff => role == UserRole.staff || role == UserRole.admin;

  ColorPalette get palette {
    final base = AppPalettes.fromName(theme);
    return dyslexiaFriendly ? base.asDyslexiaFriendly() : base;
  }

  UserProfile get activeProfile {
    if (profiles.isEmpty) {
      return UserProfile(
        id: id,
        accountId: id,
        name: name,
        clientId: id,
        dob: dateOfBirth,
        phone: primaryPhone,
        primaryPhone: primaryPhone,
        isAccountHolder: true,
      );
    }
    return profiles.firstWhere(
      (p) => p.id == activeProfileId,
      orElse: () => profiles.first,
    );
  }

  String get initials {
    final active = activeProfile;
    final parts = active.name.trim().split(' ');
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[parts.length - 1].isNotEmpty) {
      return '${parts[0][0]}${parts[parts.length - 1][0]}'.toUpperCase();
    }
    return active.name.isNotEmpty ? active.name[0].toUpperCase() : '?';
  }

  void toggleRole() {
    role = isStaff ? UserRole.patient : UserRole.staff;
  }

  void toggleLanguage() {
    language = language == AppLanguage.english ? AppLanguage.french : AppLanguage.english;
  }

  void toggleTimeFormat() {
    use24HourTime = !use24HourTime;
  }

  void toggleDyslexiaFriendly() {
    dyslexiaFriendly = !dyslexiaFriendly;
  }

  String t(String key, {List<String>? replacements}) => AppLocalizations.get(language, key, replacements);

  String translateStatus(String status) => AppLocalizations.translateStatus(language, status);

  String translateAppointmentType(String type) => AppLocalizations.translateAppointmentType(language, type);
}

late Account currentAccount;

void loadDefaultAccount() {
  currentAccount = Account(
    id: 'CL-1042',
    name: 'Jamie Chen',
    primaryEmail: 'jamie.chen@clinicflow.app',
    primaryPhone: '613-555-0142',
    dateOfBirth: DateTime(1992, 3, 12),
    role: UserRole.patient,
    activeProfileId: 'CL-1042',
    privacyStatusText: 'Review',
    profiles: [
      UserProfile(
        id: 'CL-1042',
        accountId: 'CL-1042',
        name: 'Jamie Chen',
        clientId: 'CL-1042',
        dob: DateTime(1992, 3, 12),
        phone: '613-555-0142',
        primaryPhone: '613-555-0142',
        notes: 'Patient exhibits stable post-operative recovery.',
        isAccountHolder: true,
        upcomingBooking: 'No upcoming booking',
        bookingSubInfo: '',
        lastVisit: '',
      ),
      UserProfile(
        id: 'CL-1186',
        accountId: 'CL-1042',
        name: 'Olivia Chen',
        clientId: 'CL-1186',
        dob: DateTime(1985, 8, 24),
        phone: '613-555-0186',
        primaryPhone: '613-555-0142',
        notes: 'Annual check-up completed successfully.',
        isAccountHolder: false,
        upcomingBooking: 'No upcoming booking',
        bookingSubInfo: '',
        lastVisit: '',
      ),
      UserProfile(
        id: 'CL-1253',
        accountId: 'CL-1042',
        name: 'Daniel Chen',
        clientId: 'CL-1253',
        dob: DateTime(1978, 2, 6),
        phone: '613-555-0253',
        primaryPhone: '613-555-0142',
        notes: 'Scheduled for initial consultation.',
        isAccountHolder: false,
        upcomingBooking: 'No upcoming booking',
        bookingSubInfo: '',
        lastVisit: '',
      ),
    ],
  );
}