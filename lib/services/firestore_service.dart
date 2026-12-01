import 'package:clinicflow/models/account.dart';
import 'package:clinicflow/models/clinic.dart';
import 'package:clinicflow/models/translation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FirestoreService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> get accountsRef =>
      _db.collection('accounts');

  static CollectionReference<Map<String, dynamic>> profilesRef(String accountId) =>
      accountsRef.doc(accountId).collection('profiles');

  static CollectionReference<Map<String, dynamic>> notificationsRef(String accountId) =>
      accountsRef.doc(accountId).collection('notifications');

  static CollectionReference<Map<String, dynamic>> get appointmentsRef =>
      _db.collection('appointments');

  static CollectionReference<Map<String, dynamic>> get bookedSlotsRef =>
      _db.collection('booked_slots');

  static CollectionReference<Map<String, dynamic>> get waitlistRef =>
      _db.collection('waitlist');

  static CollectionReference<Map<String, dynamic>> get openingsRef =>
      _db.collection('openings');

  static CollectionReference<Map<String, dynamic>> get clinicsRef =>
      _db.collection('clinics');

  static String _formatHm(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return currentAccount.use24HourTime
        ? '$hh:$mm'
        : '${dt.hour % 12 == 0 ? 12 : dt.hour % 12}:$mm ${dt.hour >= 12 ? 'PM' : 'AM'}';
  }

  static String _formatShortDateTime(DateTime dt) {
    final timeStr = _formatHm(dt);
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} · $timeStr';
  }

  static CollectionReference<Map<String, dynamic>> get mailRef =>
      _db.collection('mail');

  /// Queues a confirmation email document in Firestore (`mail` collection).
  /// Compatible with the Firebase Trigger Email extension.
  static Future<void> queueConfirmationEmail({
    required String toEmail,
    required String subject,
    required String text,
    String type = 'confirmation',
  }) async {
    final clean = toEmail.trim();
    if (clean.isEmpty) return;
    try {
      await mailRef.add({
        'to': [clean],
        'message': {
          'subject': subject,
          'text': text,
        },
        'type': type,
        'createdAt': DateTime.now().toIso8601String(),
      });
    } catch (_) {
      // Ignore if mail collection rules or extension are not configured.
    }
  }

  /// Loads an existing account from `accounts/{uid}` and its `profiles` subcollection,
  /// or creates them in Firestore if this is the user's first login.
  static Future<Account> loadOrCreateAccount(
    User user, {
    String? fallbackName,
    String? fallbackEmail,
    bool isDefaultDemo = false,
    bool seedSampleData = false,
    UserRole defaultRole = UserRole.patient,
  }) async {
    final selectedLanguage = currentAccount.language;
    final selectedDyslexia = currentAccount.dyslexiaFriendly;
    final accountDocRef = accountsRef.doc(user.uid);
    final accountSnap = await accountDocRef.get();

    if (!accountSnap.exists) {
      if (isDefaultDemo) {
        loadDefaultAccount();
        currentAccount.id = user.uid;
        currentAccount.primaryEmail = user.email ?? fallbackEmail ?? 'jamie.chen@clinicflow.app';
        currentAccount.language = selectedLanguage;
        currentAccount.dyslexiaFriendly = selectedDyslexia;
        for (final profile in currentAccount.profiles) {
          profile.accountId = user.uid;
        }

        await _applyClinicRoleForEmail(currentAccount);
        await accountDocRef.set(currentAccount.toMap());
        for (final profile in currentAccount.profiles) {
          await profilesRef(user.uid).doc(profile.id).set(profile.toMap());
        }
        return currentAccount;
      }

      final resolvedName = (user.displayName != null && user.displayName!.trim().isNotEmpty)
          ? user.displayName!.trim()
          : (fallbackName != null && fallbackName.trim().isNotEmpty
              ? fallbackName.trim()
              : (user.email?.split('@').first ?? 'ClinicFlow User'));
      final resolvedEmail = user.email ?? fallbackEmail ?? '';
      final holderProfileId = 'CL-${user.uid.substring(0, user.uid.length >= 6 ? 6 : user.uid.length).toUpperCase()}';

      final holderProfile = UserProfile(
        id: holderProfileId,
        accountId: user.uid,
        name: resolvedName,
        clientId: holderProfileId,
        dob: DateTime(1992, 1, 1),
        phone: '613-555-0100',
        primaryPhone: '613-555-0100',
        isAccountHolder: true,
        upcomingBooking: 'No upcoming booking',
      );

      final newAccount = Account(
        id: user.uid,
        name: resolvedName,
        primaryEmail: resolvedEmail,
        primaryPhone: '613-555-0100',
        dateOfBirth: DateTime(1992, 1, 1),
        role: defaultRole,
        profiles: [holderProfile],
        activeProfileId: holderProfileId,
        language: selectedLanguage,
        dyslexiaFriendly: selectedDyslexia,
      );

      await _applyClinicRoleForEmail(newAccount);
      await accountDocRef.set(newAccount.toMap());
      await profilesRef(user.uid).doc(holderProfile.id).set(holderProfile.toMap());

      currentAccount = newAccount;
      return currentAccount;
    }

    final data = accountSnap.data()!;
    final profilesSnap = await profilesRef(user.uid).get();
    final loadedProfiles = profilesSnap.docs
        .map((d) => UserProfile.fromMap(d.data(), docId: d.id, parentAccountId: user.uid))
        .toList();

    loadedProfiles.sort((a, b) {
      if (a.isAccountHolder != b.isAccountHolder) {
        return a.isAccountHolder ? -1 : 1;
      }
      return a.name.compareTo(b.name);
    });

    if (loadedProfiles.isEmpty) {
      final holderId = 'CL-${user.uid.substring(0, user.uid.length >= 6 ? 6 : user.uid.length).toUpperCase()}';
      final fallbackProfile = UserProfile(
        id: holderId,
        accountId: user.uid,
        name: data['name'] ?? user.displayName ?? 'ClinicFlow User',
        clientId: holderId,
        dob: DateTime.tryParse(data['dateOfBirth'] ?? '') ?? DateTime(1992, 1, 1),
        phone: data['primaryPhone'] ?? '613-555-0100',
        primaryPhone: data['primaryPhone'] ?? '613-555-0100',
        isAccountHolder: true,
      );
      loadedProfiles.add(fallbackProfile);
      await profilesRef(user.uid).doc(fallbackProfile.id).set(fallbackProfile.toMap());
    }

    final loadedAccount = Account.fromMap(data, profiles: loadedProfiles);
    loadedAccount.id = user.uid;
    if (loadedAccount.primaryEmail.isEmpty && (user.email?.isNotEmpty ?? false)) {
      loadedAccount.primaryEmail = user.email!;
    }
    var changed = false;
    if (defaultRole == UserRole.admin && loadedAccount.role == UserRole.patient) {
      loadedAccount.role = UserRole.admin;
      changed = true;
    }
    if (await _applyClinicRoleForEmail(loadedAccount)) {
      changed = true;
    }
    if (changed) {
      await accountDocRef.set({
        'role': loadedAccount.role.name,
        'clinicId': loadedAccount.clinicId,
      }, SetOptions(merge: true));
    }
    currentAccount = loadedAccount;
    return currentAccount;
  }

  static Future<void> _seedDefaultNotifications(String accountId) async {
    final existing = await notificationsRef(accountId).limit(1).get();
    if (existing.docs.isNotEmpty) return;

    await addNotification(
      accountId,
      title: currentAccount.t('medication_reminder'),
      description: currentAccount.t('remember_medication'),
      type: 'reminder',
    );
  }

  static Future<void> _seedDefaultAppointments(
    String accountId, {
    required String profileId,
    required String clientName,
  }) async {
    final existing = await appointmentsRef.where('accountId', isEqualTo: accountId).limit(1).get();
    if (existing.docs.isNotEmpty) return;

    final now = DateTime.now();
    final todayBase = DateTime(now.year, now.month, now.day);
    final defaults = [
      Appointment(
        id: 'appt_${accountId}_1',
        accountId: accountId,
        profileId: profileId,
        clientName: clientName,
        dateTime: todayBase.add(const Duration(days: 1, hours: 14)),
        duration: const Duration(minutes: 30),
        description: 'Follow-up',
        reason: 'Post-visit check',
        status: 'Upcoming',
      ),
      Appointment(
        id: 'appt_${accountId}_2',
        accountId: accountId,
        profileId: profileId,
        clientName: clientName,
        dateTime: todayBase.add(const Duration(days: 3, hours: 10)),
        duration: const Duration(minutes: 45),
        description: 'Initial consultation',
        reason: 'General wellness assessment',
        status: 'Confirmed',
      ),
    ];

    for (final appt in defaults) {
      await appointmentsRef.doc(appt.id).set(appt.toMap());
      await bookedSlotsRef.doc(appt.id).set({
        'appointmentId': appt.id,
        'dateTime': appt.dateTime.toIso8601String(),
        'duration': appt.duration.inMinutes > 0 ? appt.duration.inMinutes : 60,
      });
    }
  }

  static Future<void> saveAccount(Account account) async {
    if (account.id.isEmpty) return;
    await accountsRef.doc(account.id).set(account.toMap(), SetOptions(merge: true));
  }

  // --- Notifications / Announcements ---

  static Stream<List<Announcement>> streamNotifications(String accountId) {
    if (accountId.isEmpty) return const Stream.empty();
    return notificationsRef(accountId).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => Announcement.fromMap(d.data(), docId: d.id))
          .where((a) => a.isVisible)
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  static Future<void> addNotification(
    String accountId, {
    required String title,
    required String description,
    String type = 'info',
  }) async {
    if (accountId.isEmpty) return;
    final docRef = notificationsRef(accountId).doc();
    final announcement = Announcement(
      id: docRef.id,
      title: title,
      description: description,
      type: type,
      isVisible: true,
      createdAt: DateTime.now(),
    );
    await docRef.set(announcement.toMap());
  }

  static Future<void> dismissNotification(String accountId, String notificationId) async {
    if (accountId.isEmpty || notificationId.isEmpty) return;
    await notificationsRef(accountId).doc(notificationId).set({
      'isVisible': false,
    }, SetOptions(merge: true));
  }

  static Future<void> sendClinicAnnouncement({
    required String title,
    required String description,
  }) async {
    final accountsSnap = await accountsRef.get();
    if (accountsSnap.docs.isEmpty && currentAccount.id.isNotEmpty) {
      await addNotification(currentAccount.id, title: title, description: description, type: 'clinic');
      return;
    }
    for (final doc in accountsSnap.docs) {
      await addNotification(doc.id, title: title, description: description, type: 'clinic');
    }
  }

  static Future<void> sendMedicationReminder({
    required String accountId,
    required String patientName,
    required String instructions,
  }) async {
    final targetId = accountId.isNotEmpty ? accountId : currentAccount.id;
    await addNotification(
      targetId,
      title: '${currentAccount.t('medication_reminder')} • $patientName',
      description: instructions,
      type: 'medication',
    );
  }

  // --- Waitlist & Openings ---

  static Stream<List<WaitlistEntry>> streamWaitlistForAccount(String accountId) {
    if (accountId.isEmpty) return const Stream.empty();
    return waitlistRef.where('accountId', isEqualTo: accountId).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => WaitlistEntry.fromMap(d.data(), docId: d.id))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  static Future<String> joinWaitlist(WaitlistEntry entry) async {
    final docRef = waitlistRef.doc();
    entry.id = docRef.id;
    await docRef.set(entry.toMap());
    await addNotification(
      entry.accountId,
      title: currentAccount.t('notif_waitlist_joined_title'),
      description: currentAccount.t(
        'notif_waitlist_joined_desc',
        replacements: [entry.clientName, _formatShortDateTime(entry.preferredDateTime)],
      ),
      type: 'waitlist',
    );
    return docRef.id;
  }

  static Future<void> leaveWaitlist(String entryId) async {
    if (entryId.isEmpty) return;
    await waitlistRef.doc(entryId).delete();
  }

  static Stream<List<ClinicOpening>> streamOpenings() {
    return openingsRef.snapshots().map((snap) {
      final now = DateTime.now();
      final list = snap.docs
          .map((d) => ClinicOpening.fromMap(d.data(), docId: d.id))
          .where((o) => o.dateTime.isAfter(now))
          .toList();
      list.sort((a, b) => a.dateTime.compareTo(b.dateTime));
      return list;
    });
  }

  static Future<void> claimOpening(String openingId) async {
    if (openingId.isEmpty) return;
    await openingsRef.doc(openingId).delete();
  }

  // --- Profiles (subcollection under accounts/{accountId}/profiles) ---

  static Stream<List<UserProfile>> streamProfiles(String accountId) {
    return profilesRef(accountId).snapshots().map((snap) {
      final list = snap.docs
          .map((d) => UserProfile.fromMap(d.data(), docId: d.id, parentAccountId: accountId))
          .toList();
      list.sort((a, b) {
        if (a.isAccountHolder != b.isAccountHolder) {
          return a.isAccountHolder ? -1 : 1;
        }
        return a.name.compareTo(b.name);
      });
      if (accountId == currentAccount.id && list.isNotEmpty) {
        currentAccount.profiles = list;
        if (!list.any((p) => p.id == currentAccount.activeProfileId)) {
          currentAccount.activeProfileId = list.first.id;
        }
      }
      return list;
    });
  }

  static Stream<List<UserProfile>> streamAllProfilesForStaff() {
    return _db.collectionGroup('profiles').snapshots().map((snap) {
      final list = snap.docs.map((d) {
        final parentAccountId = d.reference.parent.parent?.id ?? '';
        return UserProfile.fromMap(d.data(), docId: d.id, parentAccountId: parentAccountId);
      }).toList();
      list.sort((a, b) => a.name.compareTo(b.name));
      return list;
    });
  }

  static Future<void> saveProfile(String accountId, UserProfile profile) async {
    if (accountId.isEmpty) return;
    profile.accountId = accountId;
    await profilesRef(accountId).doc(profile.id).set(profile.toMap(), SetOptions(merge: true));
  }

  static Future<void> deleteProfile(String accountId, String profileId) async {
    if (accountId.isEmpty) return;
    await profilesRef(accountId).doc(profileId).delete();
  }

  // --- Appointments (top-level collection, separate from accounts) ---

  static Stream<List<Appointment>> streamAccountAppointments(String accountId) {
    return appointmentsRef
        .where('accountId', isEqualTo: accountId)
        .snapshots()
        .map((snap) {
      final list = snap.docs
          .map((d) => Appointment.fromMap(d.data(), docId: d.id))
          .toList();
      list.sort((a, b) => a.dateTime.compareTo(b.dateTime));
      return list;
    });
  }

  static Stream<List<Appointment>> streamAllAppointments() {
    return appointmentsRef.snapshots().map((snap) {
      final list = snap.docs
          .map((d) => Appointment.fromMap(d.data(), docId: d.id))
          .toList();
      list.sort((a, b) => a.dateTime.compareTo(b.dateTime));
      return list;
    });
  }

  static Stream<List<BookedSlot>> streamBookedSlots() {
    return bookedSlotsRef.snapshots().map((snap) {
      return snap.docs
          .map((d) => BookedSlot.fromMap(d.data(), docId: d.id))
          .toList();
    });
  }

  static Future<String> createAppointment(Appointment appointment) async {
    final docRef = appointment.id.isNotEmpty
        ? appointmentsRef.doc(appointment.id)
        : appointmentsRef.doc();
    appointment.id = docRef.id;
    await docRef.set(appointment.toMap());
    await bookedSlotsRef.doc(docRef.id).set({
      'appointmentId': docRef.id,
      'clinicId': appointment.clinicId,
      'dateTime': appointment.dateTime.toIso8601String(),
      'duration': appointment.duration.inMinutes > 0 ? appointment.duration.inMinutes : 60,
    });

    if (appointment.accountId.isNotEmpty && appointment.profileId.isNotEmpty) {
      final dt = appointment.dateTime;
      final end = appointment.endDateTime;
      final startStr = _formatHm(dt);
      final endStr = _formatHm(end);
      const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
      final summary = '${weekdays[dt.weekday - 1]}, ${dt.day} ${months[dt.month - 1]} · $startStr–$endStr';
      final subInfo = '${appointment.description} · ${appointment.status}';

      await profilesRef(appointment.accountId).doc(appointment.profileId).set({
        'upcomingBooking': summary,
        'bookingSubInfo': subInfo,
      }, SetOptions(merge: true));

      await addNotification(
        appointment.accountId,
        title: currentAccount.t('notif_booked_title'),
        description: currentAccount.t(
          'notif_booked_desc',
          replacements: [appointment.clientName, _formatShortDateTime(appointment.dateTime)],
        ),
        type: 'appointment',
      );

      String targetEmail = appointment.accountId == currentAccount.id ? currentAccount.primaryEmail : '';
      if (targetEmail.isEmpty) {
        try {
          final accSnap = await accountsRef.doc(appointment.accountId).get();
          targetEmail = (accSnap.data()?['primaryEmail'] as String?) ?? '';
        } catch (_) {}
      }
      if (targetEmail.isNotEmpty) {
        await queueConfirmationEmail(
          toEmail: targetEmail,
          subject: 'ClinicFlow Appointment Confirmation',
          text: 'Your appointment for ${appointment.clientName} is booked for $summary (${appointment.description}).',
          type: 'appointment_confirmation',
        );
      }
    }

    return docRef.id;
  }

  static Future<void> updateAppointmentStatus(String appointmentId, String newStatus) async {
    final docSnap = await appointmentsRef.doc(appointmentId).get();
    await appointmentsRef.doc(appointmentId).update({'status': newStatus});
    if (docSnap.exists) {
      final appt = Appointment.fromMap(docSnap.data()!, docId: docSnap.id);
      if (appt.accountId.isNotEmpty) {
        await addNotification(
          appt.accountId,
          title: currentAccount.t('notif_status_title'),
          description: currentAccount.t(
            'notif_status_desc',
            replacements: [appt.clientName, currentAccount.translateStatus(newStatus)],
          ),
          type: 'appointment',
        );
      }
    }
  }

  static Future<void> updateAppointmentDateTime(String appointmentId, DateTime newDateTime) async {
    await appointmentsRef.doc(appointmentId).update({'dateTime': newDateTime.toIso8601String()});
    await bookedSlotsRef.doc(appointmentId).set({
      'appointmentId': appointmentId,
      'dateTime': newDateTime.toIso8601String(),
    }, SetOptions(merge: true));
  }

  static Future<void> cancelAppointment(String appointmentId) async {
    final docSnap = await appointmentsRef.doc(appointmentId).get();
    Appointment? cancelledAppt;
    if (docSnap.exists) {
      cancelledAppt = Appointment.fromMap(docSnap.data()!, docId: docSnap.id);
    }

    await appointmentsRef.doc(appointmentId).delete();
    await bookedSlotsRef.doc(appointmentId).delete();

    if (cancelledAppt != null) {
      if (cancelledAppt.accountId.isNotEmpty) {
        await addNotification(
          cancelledAppt.accountId,
          title: currentAccount.t('notif_cancelled_title'),
          description: currentAccount.t(
            'notif_cancelled_desc',
            replacements: [cancelledAppt.clientName, _formatShortDateTime(cancelledAppt.dateTime)],
          ),
          type: 'appointment',
        );
      }

      if (cancelledAppt.dateTime.isAfter(DateTime.now())) {
        final openingRef = openingsRef.doc();
        final opening = ClinicOpening(
          id: openingRef.id,
          dateTime: cancelledAppt.dateTime,
          durationMinutes: cancelledAppt.duration.inMinutes > 0 ? cancelledAppt.duration.inMinutes : 60,
        );
        await openingRef.set(opening.toMap());

        final waitlistSnap = await waitlistRef.get();
        final notifiedAccounts = <String>{};
        for (final wDoc in waitlistSnap.docs) {
          final entry = WaitlistEntry.fromMap(wDoc.data(), docId: wDoc.id);
          if (entry.accountId.isNotEmpty && !notifiedAccounts.contains(entry.accountId)) {
            notifiedAccounts.add(entry.accountId);
            await addNotification(
              entry.accountId,
              title: currentAccount.t('notif_waitlist_open_title'),
              description: currentAccount.t(
                'notif_waitlist_open_desc',
                replacements: [_formatShortDateTime(cancelledAppt.dateTime)],
              ),
              type: 'waitlist',
            );
          }
        }
      }
    }
  }

  // --- Clinics, Roles & Statistics ---

  static Future<bool> _applyClinicRoleForEmail(Account account) async {
    final email = account.primaryEmail.toLowerCase().trim();
    if (email.isEmpty) return false;
    try {
      final snap = await clinicsRef.get();
      final clinics = snap.docs
          .map((d) => Clinic.fromMap(d.data(), docId: d.id))
          .toList();

      for (final c in clinics) {
        if (c.adminEmail.isNotEmpty && c.adminEmail == email) {
          final changed = account.role != UserRole.admin || account.clinicId != c.id;
          account.role = UserRole.admin;
          account.clinicId = c.id;
          return changed;
        }
      }

      for (final c in clinics) {
        if (c.staffEmails.contains(email)) {
          final changed = account.role != UserRole.staff || account.clinicId != c.id;
          account.role = UserRole.staff;
          account.clinicId = c.id;
          return changed;
        }
      }

      if (account.clinicId.isNotEmpty) {
        final matchingClinic = clinics.where((c) => c.id == account.clinicId).toList();
        if (matchingClinic.isNotEmpty) {
          account.role = UserRole.patient;
          account.clinicId = '';
          return true;
        }
      }
    } catch (_) {
      // Ignore if clinics collection is not yet readable
    }
    return false;
  }

  static Stream<List<Clinic>> streamClinics() {
    return clinicsRef.snapshots().map((snap) {
      return snap.docs
          .map((doc) => Clinic.fromMap(doc.data(), docId: doc.id))
          .toList();
    });
  }

  static Future<List<Clinic>> fetchClinics() async {
    try {
      final snap = await clinicsRef.get();
      return snap.docs
          .map((doc) => Clinic.fromMap(doc.data(), docId: doc.id))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<String> addClinic(Clinic clinic) async {
    final docRef = clinic.id.isNotEmpty ? clinicsRef.doc(clinic.id) : clinicsRef.doc();
    final saved = clinic.copyWith(id: docRef.id);
    await docRef.set(saved.toMap(), SetOptions(merge: true));
    if (saved.adminEmail.isNotEmpty) {
      await _tryUpdateAccountRoleByEmail(saved.adminEmail, UserRole.admin, saved.id);
    }
    return docRef.id;
  }

  static Future<void> updateClinic(Clinic clinic) async {
    if (clinic.id.isEmpty) return;
    await clinicsRef.doc(clinic.id).set(clinic.toMap(), SetOptions(merge: true));
  }

  static Future<void> updateClinicRatingAndReviews(
    String clinicId,
    double rating,
    int reviewCount,
  ) async {
    if (clinicId.isEmpty) return;
    await clinicsRef.doc(clinicId).set({
      'rating': rating,
      'reviewCount': reviewCount,
    }, SetOptions(merge: true));
  }

  static Future<void> setClinicAdminByEmail(String clinicId, String email) async {
    final cleanEmail = email.toLowerCase().trim();
    if (clinicId.isEmpty || cleanEmail.isEmpty) return;
    await clinicsRef.doc(clinicId).set({'adminEmail': cleanEmail}, SetOptions(merge: true));
    await _tryUpdateAccountRoleByEmail(cleanEmail, UserRole.admin, clinicId);
  }

  static Future<void> joinClinicAsStaff(String clinicId, Account account) async {
    final cleanEmail = account.primaryEmail.toLowerCase().trim();
    if (clinicId.isEmpty) return;
    if (cleanEmail.isNotEmpty) {
      await clinicsRef.doc(clinicId).set({
        'staffEmails': FieldValue.arrayUnion([cleanEmail]),
      }, SetOptions(merge: true));
    }
    account.clinicId = clinicId;
    if (!account.isAdmin) {
      account.role = UserRole.staff;
    }
    await saveAccount(account);
  }

  static Future<void> addStaffToClinic(String clinicId, String email) async {
    final cleanEmail = email.toLowerCase().trim();
    if (clinicId.isEmpty || cleanEmail.isEmpty) return;
    await clinicsRef.doc(clinicId).set({
      'staffEmails': FieldValue.arrayUnion([cleanEmail]),
    }, SetOptions(merge: true));
    await _tryUpdateAccountRoleByEmail(cleanEmail, UserRole.staff, clinicId);
  }

  static Future<void> removeStaffFromClinic(String clinicId, String email) async {
    final cleanEmail = email.toLowerCase().trim();
    if (clinicId.isEmpty || cleanEmail.isEmpty) return;
    await clinicsRef.doc(clinicId).set({
      'staffEmails': FieldValue.arrayRemove([cleanEmail]),
    }, SetOptions(merge: true));
    await _tryUpdateAccountRoleByEmail(cleanEmail, UserRole.patient, '');
  }

  static Future<void> _tryUpdateAccountRoleByEmail(
    String email,
    UserRole role,
    String clinicId,
  ) async {
    try {
      final snap = await accountsRef.where('primaryEmail', isEqualTo: email).get();
      for (final doc in snap.docs) {
        await doc.reference.set({
          'role': role.name,
          'clinicId': clinicId,
        }, SetOptions(merge: true));
      }
    } catch (_) {
      // Cross-account update may be blocked by owner-only rules; resolved on user login via _applyClinicRoleForEmail
    }
  }

  static Future<void> addOpening(ClinicOpening opening) async {
    final docRef = opening.id.isNotEmpty ? openingsRef.doc(opening.id) : openingsRef.doc();
    opening.id = docRef.id;
    await docRef.set(opening.toMap());
  }

  static Stream<Map<String, bool>> streamAccountVirtualCheckInMap() {
    return accountsRef.snapshots().map((snap) {
      final result = <String, bool>{};
      for (final doc in snap.docs) {
        result[doc.id] = (doc.data()['virtualCheckInEnabled'] as bool?) ?? true;
      }
      return result;
    });
  }

  // --- Demo data (for presentations / Design Day) ---

  static const List<String> _demoStaffEmails = [
    'reception@clinicflow.app',
    'nurse.martin@clinicflow.app',
  ];

  static String _demoId(DateTime day, int n) =>
      'demo_${day.year}${day.month.toString().padLeft(2, '0')}${day.day.toString().padLeft(2, '0')}_$n';

  static String _demoBookingSummary(Appointment appt) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    final dt = appt.dateTime;
    final end = appt.endDateTime;
    String hm(DateTime t) => _formatHm(t);
    return '${weekdays[dt.weekday - 1]}, ${dt.day} ${months[dt.month - 1]} · ${hm(dt)}–${hm(end)}';
  }

  /// Fills the clinic with a realistic day of activity so the staff screens are not empty:
  /// today's appointments in every status, a few bookings later this week,
  /// open slots, a waitlist entry and two staff members.
  /// Safe to run more than once: it overwrites the same demo records instead of duplicating them.
  /// Returns the number of appointments written.
  static Future<int> seedDemoDay(String clinicId) async {
    if (clinicId.isEmpty) return 0;

    final snap = await _db.collectionGroup('profiles').get();
    final patients = snap.docs
        .map((d) => UserProfile.fromMap(d.data(), docId: d.id, parentAccountId: d.reference.parent.parent?.id ?? ''))
        .where((p) =>
            p.accountId.isNotEmpty &&
            p.accountId != currentAccount.id &&
            p.name.trim().isNotEmpty &&
            p.name.trim().toLowerCase() != 'first last')
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    if (patients.isEmpty) return 0;

    String type(String key) => AppLocalizations.get(AppLanguage.english, key, null);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // (day offset, hour, minute, minutes, type key, reason, status)
    final plan = <List<Object>>[
      [0, 8, 30, 30, 'routine_checkup', 'Annual physical', 'Done'],
      [0, 9, 15, 15, 'prescription_renewal', 'Blood pressure medication', 'Done'],
      [0, 10, 0, 30, 'vaccination', 'Flu shot', 'No-show'],
      [0, 10, 45, 45, 'initial_consultation', 'Recurring headaches', 'In progress'],
      [0, 11, 30, 30, 'follow_up', 'Review lab results', 'Checked in'],
      [0, 13, 30, 30, 'lab_review', 'Cholesterol panel', 'Confirmed'],
      [0, 15, 0, 15, 'follow_up', 'Medication check', 'Upcoming'],
      [1, 9, 30, 30, 'mental_health', 'Stress and sleep', 'Confirmed'],
      [2, 14, 0, 45, 'specialist_consultation', 'Knee pain referral', 'Upcoming'],
      [3, 11, 0, 30, 'routine_checkup', 'Child wellness visit', 'Upcoming'],
    ];

    var written = 0;
    for (var i = 0; i < plan.length; i++) {
      final row = plan[i];
      final day = today.add(Duration(days: row[0] as int));
      final dt = DateTime(day.year, day.month, day.day, row[1] as int, row[2] as int);
      final patient = patients[i % patients.length];
      final appt = Appointment(
        id: _demoId(today, i + 1),
        accountId: patient.accountId,
        profileId: patient.id,
        clinicId: clinicId,
        clientName: patient.name,
        dateTime: dt,
        duration: Duration(minutes: row[3] as int),
        description: type(row[4] as String),
        reason: row[5] as String,
        status: row[6] as String,
      );
      await appointmentsRef.doc(appt.id).set(appt.toMap());
      await bookedSlotsRef.doc(appt.id).set({
        'appointmentId': appt.id,
        'clinicId': clinicId,
        'dateTime': dt.toIso8601String(),
        'duration': row[3] as int,
      });
      if (dt.isAfter(now)) {
        try {
          await profilesRef(patient.accountId).doc(patient.id).set({
            'upcomingBooking': _demoBookingSummary(appt),
            'bookingSubInfo': '${appt.description} · ${appt.status}',
          }, SetOptions(merge: true));
        } catch (_) {
          // Profile summary is optional; ignore if rules block it.
        }
      }
      written++;
    }

    // Open slots tomorrow, so patients can grab them.
    final tomorrow = today.add(const Duration(days: 1));
    for (final hm in const [[11, 0], [16, 0]]) {
      final dt = DateTime(tomorrow.year, tomorrow.month, tomorrow.day, hm[0], hm[1]);
      await addOpening(ClinicOpening(id: 'demo_opening_${hm[0]}', clinicId: clinicId, dateTime: dt, durationMinutes: 30));
    }

    // One patient waiting for an earlier slot (shows the waitlist in action when an appointment is cancelled).
    final waiting = patients[patients.length > 1 ? 1 : 0];
    final entry = WaitlistEntry(
      id: 'demo_waitlist_1',
      accountId: waiting.accountId,
      profileId: waiting.id,
      clinicId: clinicId,
      clientName: waiting.name,
      preferredDateTime: DateTime(today.year, today.month, today.day, 15, 0),
      appointmentType: type('follow_up'),
    );
    await waitlistRef.doc(entry.id).set(entry.toMap());

    // Staff members.
    await clinicsRef.doc(clinicId).set({
      'staffEmails': FieldValue.arrayUnion(_demoStaffEmails),
    }, SetOptions(merge: true));

    // Old-style hours ("Open · Closes 18:00") -> show opening and closing time.
    final clinicDoc = await clinicsRef.doc(clinicId).get();
    final hours = (clinicDoc.data()?['hoursStatus'] as String?) ?? '';
    if (hours.startsWith('Open · Closes ')) {
      await clinicsRef.doc(clinicId).set({
        'hoursStatus': 'Mon–Fri · 08:00–${hours.substring('Open · Closes '.length)}',
      }, SetOptions(merge: true));
    }

    return written;
  }

  /// Removes everything created by [seedDemoDay], whatever day it was loaded.
  /// Real appointments are never touched: only documents whose id starts with "demo_".
  static Future<void> clearDemoDay(String clinicId) async {
    final demoAppts = await appointmentsRef
        .where('id', isGreaterThanOrEqualTo: 'demo_')
        .where('id', isLessThan: 'demo`')
        .get();
    for (final doc in demoAppts.docs) {
      final appt = Appointment.fromMap(doc.data(), docId: doc.id);
      // Reset the patient's booking summary only if it still shows this demo appointment.
      if (appt.accountId.isNotEmpty && appt.profileId.isNotEmpty) {
        try {
          final profileRef = profilesRef(appt.accountId).doc(appt.profileId);
          final profile = await profileRef.get();
          if (profile.data()?['upcomingBooking'] == _demoBookingSummary(appt)) {
            await profileRef.set({
              'upcomingBooking': 'No upcoming booking',
              'bookingSubInfo': '',
            }, SetOptions(merge: true));
          }
        } catch (_) {
          // Optional clean-up; ignore if rules block it.
        }
      }
      await appointmentsRef.doc(doc.id).delete();
      await bookedSlotsRef.doc(doc.id).delete();
    }
    for (final h in const [11, 16]) {
      await openingsRef.doc('demo_opening_$h').delete();
    }
    await waitlistRef.doc('demo_waitlist_1').delete();
    if (clinicId.isNotEmpty) {
      await clinicsRef.doc(clinicId).set({
        'staffEmails': FieldValue.arrayRemove(_demoStaffEmails),
      }, SetOptions(merge: true));
    }
  }
}
