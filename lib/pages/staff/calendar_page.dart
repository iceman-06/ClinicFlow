import 'package:clinicflow/models/account.dart';
import 'package:clinicflow/models/translation.dart';
import 'package:clinicflow/services/firestore_service.dart';
import 'package:clinicflow/widgets/common_widgets.dart';
import 'package:material_ui/material_ui.dart';

const List<String> kStaffBookingTimeSlots = [
  '09:00', '10:00', '11:00', '12:00', '13:00', '14:00', '15:00', '16:00', '17:00',
];

List<String> getAvailableStaffSlotsForDate(DateTime date) {
  final now = DateTime.now();
  return kStaffBookingTimeSlots.where((slot) {
    final parts = slot.split(':').map(int.parse).toList();
    final dt = DateTime(date.year, date.month, date.day, parts[0], parts[1]);
    return !dt.isBefore(now);
  }).toList();
}

class CalendarCell extends StatefulWidget {
  final int? dayNumber;
  final bool isSelected;
  final bool canSelect;
  final bool isPast;
  final bool hasAppointment;
  final VoidCallback? onTap;

  const CalendarCell({
    super.key,
    required this.dayNumber,
    required this.isSelected,
    required this.canSelect,
    required this.isPast,
    this.hasAppointment = false,
    required this.onTap,
  });

  @override
  State<CalendarCell> createState() => _CalendarCellState();
}

class _CalendarCellState extends State<CalendarCell> {
  @override
  Widget build(BuildContext context) {
    if (widget.dayNumber == null) {
      return Container();
    }

    Color textColor = widget.canSelect
        ? (widget.isSelected ? Colors.white : currentAccount.palette.textPrimary)
        : currentAccount.palette.textSecondary;

    if (widget.isPast && !widget.isSelected) {
      textColor = textColor.withAlpha(120);
    }

    return TextButton(
      onPressed: widget.canSelect ? widget.onTap : null,
      style: TextButton.styleFrom(
        foregroundColor: Colors.white,
        padding: EdgeInsets.zero,
      ),
      child: Container(
        alignment: Alignment.center,
        margin: const EdgeInsets.all(2.0),
        decoration: BoxDecoration(
          color: widget.isSelected
              ? currentAccount.palette.primary
              : currentAccount.palette.background,
          borderRadius: BorderRadius.circular(12.0),
        ),
        child: BetterText(
          text: "${widget.dayNumber}\n${widget.hasAppointment ? '●' : (widget.isPast ? ' ' : '○')}",
          colour: textColor,
          align: TextAlign.center,
        ),
      ),
    );
  }
}

class MonthCalendarView extends StatelessWidget {
  final int offset;
  final int selectedDay;
  final ValueChanged<int> onDaySelected;
  final List<Appointment> appointments;

  const MonthCalendarView({
    super.key,
    required this.offset,
    required this.selectedDay,
    required this.onDaySelected,
    required this.appointments,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final targetDate = DateTime(now.year, now.month + offset, 1);
    final year = targetDate.year;
    final month = targetDate.month;

    final daysInMonth = DateTime(year, month + 1, 0).day;
    final firstDayWeekday = targetDate.weekday;
    final leadingSpaces = firstDayWeekday - 1;

    final dayLabels = [
      currentAccount.t('day_m'),
      currentAccount.t('day_tu'),
      currentAccount.t('day_w'),
      currentAccount.t('day_th'),
      currentAccount.t('day_f'),
      currentAccount.t('day_sa'),
      currentAccount.t('day_su'),
    ];

    return GridView.count(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      primary: false,
      crossAxisCount: 7,
      mainAxisExtent: 40.0,
      shrinkWrap: true,
      children: <Widget>[
        for (String dayLabel in dayLabels)
          Container(
            alignment: Alignment.center,
            child: BetterText(text: dayLabel),
          ),
        for (int n = 0; n < 42; n++) ...[
          if (n < leadingSpaces || n >= leadingSpaces + daysInMonth)
            const CalendarCell(
              dayNumber: null,
              isSelected: false,
              canSelect: false,
              isPast: false,
              onTap: null,
            )
          else ...[
            () {
              final dayNum = n - leadingSpaces + 1;
              final cellDate = DateTime(year, month, dayNum);
              final isPast = cellDate.isBefore(DateTime(now.year, now.month, now.day));
              final hasAppt = appointments.any((a) =>
                  a.dateTime.year == year && a.dateTime.month == month && a.dateTime.day == dayNum);
              return CalendarCell(
                key: ValueKey('staff_cell_${year}_${month}_$dayNum'),
                dayNumber: dayNum,
                isSelected: selectedDay == dayNum,
                canSelect: true,
                isPast: isPast,
                hasAppointment: hasAppt,
                onTap: () => onDaySelected(dayNum),
              );
            }()
          ]
        ],
      ],
    );
  }
}

class StaffChooseTimeSection extends StatefulWidget {
  final DateTime selectedDate;
  final String? initialSlot;
  final List<String> openSlots;
  final List<UserProfile> profiles;
  final ValueChanged<DateTime>? onDateSelected;

  const StaffChooseTimeSection({
    super.key,
    required this.selectedDate,
    this.initialSlot,
    required this.openSlots,
    required this.profiles,
    this.onDateSelected,
  });

  @override
  State<StaffChooseTimeSection> createState() => _StaffChooseTimeSectionState();
}

class _StaffChooseTimeSectionState extends State<StaffChooseTimeSection> {
  String? _selectedSlot;
  String? _selectedProfileId;
  late String _visitPurpose;
  int _durationMinutes = 30;
  bool _isSubmitting = false;

  final TextEditingController _reasonController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  static const List<int> _lengthOptions = [15, 30, 45, 60, 0];

  @override
  void initState() {
    super.initState();
    _visitPurpose = AppLocalizations.appointmentTypeKeys.first;
    _syncSelections();
  }

  @override
  void didUpdateWidget(covariant StaffChooseTimeSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedDate != widget.selectedDate ||
        oldWidget.initialSlot != widget.initialSlot ||
        oldWidget.openSlots != widget.openSlots ||
        oldWidget.profiles != widget.profiles) {
      _syncSelections();
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _syncSelections() {
    if (widget.openSlots.isEmpty) {
      _selectedSlot = null;
    } else if (widget.initialSlot != null && widget.openSlots.contains(widget.initialSlot)) {
      _selectedSlot = widget.initialSlot;
    } else if (_selectedSlot == null || !widget.openSlots.contains(_selectedSlot)) {
      _selectedSlot = widget.openSlots.first;
    }

    if (widget.profiles.isEmpty) {
      _selectedProfileId = null;
    } else if (_selectedProfileId == null || !widget.profiles.any((p) => p.id == _selectedProfileId)) {
      _selectedProfileId = widget.profiles.first.id;
    }
  }

  String _lengthLabel(int mins) {
    switch (mins) {
      case 15: return currentAccount.t('length_15');
      case 30: return currentAccount.t('length_30');
      case 45: return currentAccount.t('length_45');
      case 60: return currentAccount.t('length_60');
      default: return currentAccount.t('unknown_length');
    }
  }

  String _formatEndTime(String startSlot, int mins) {
    final effectiveMins = mins > 0 ? mins : 60;
    final parts = startSlot.split(':').map(int.parse).toList();
    final total = parts[0] * 60 + parts[1] + effectiveMins;
    final h = (total ~/ 60) % 24;
    final m = total % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  Future<void> _submitBooking() async {
    if (_selectedSlot == null || _isSubmitting || widget.profiles.isEmpty) return;
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(currentAccount.t('error_reason_required'))),
      );
      return;
    }

    final targetProfile = widget.profiles.firstWhere(
      (p) => p.id == _selectedProfileId,
      orElse: () => widget.profiles.first,
    );

    setState(() => _isSubmitting = true);
    try {
      final parts = _selectedSlot!.split(':').map(int.parse).toList();
      final apptDateTime = DateTime(
        widget.selectedDate.year,
        widget.selectedDate.month,
        widget.selectedDate.day,
        parts[0],
        parts[1],
      );
      final notes = _notesController.text.trim();
      final ownerAccountId = targetProfile.accountId.isNotEmpty ? targetProfile.accountId : currentAccount.id;

      await FirestoreService.createAppointment(
        Appointment(
          id: '',
          accountId: ownerAccountId,
          profileId: targetProfile.id,
          clinicId: currentAccount.clinicId,
          clientName: targetProfile.name,
          dateTime: apptDateTime,
          duration: Duration(minutes: _durationMinutes),
          description: currentAccount.t(_visitPurpose),
          reason: reason,
          status: 'Confirmed',
          notes: notes,
        ),
      );

      if (notes.isNotEmpty) {
        final existing = targetProfile.notes.trim();
        targetProfile.notes = existing.isEmpty
            ? notes
            : '$existing\nAppointment note: $notes';
        await FirestoreService.saveProfile(ownerAccountId, targetProfile);
      }

      if (!mounted) return;
      _reasonController.clear();
      _notesController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(currentAccount.t('appointment_booked'))),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = currentAccount.palette;
    final monday = widget.selectedDate.subtract(Duration(days: widget.selectedDate.weekday - 1));
    final weekDays = List.generate(7, (i) => monday.add(Duration(days: i)));

    final targetProfile = widget.profiles.isEmpty
        ? currentAccount.activeProfile
        : widget.profiles.firstWhere(
            (p) => p.id == _selectedProfileId,
            orElse: () => widget.profiles.first,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 28),

        // Clickable 7-day strip around selected date
        Row(
          children: [
            for (final day in weekDays) ...[
              () {
                final selected = day.year == widget.selectedDate.year &&
                    day.month == widget.selectedDate.month &&
                    day.day == widget.selectedDate.day;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2.5),
                    child: GestureDetector(
                      onTap: () => widget.onDateSelected?.call(day),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: selected ? palette.primary : palette.background,
                          borderRadius: BorderRadius.circular(12.0),
                          border: Border.all(
                            color: selected ? palette.primary : palette.smoke,
                          ),
                        ),
                        child: Column(
                          children: [
                            BetterText(
                              text: getWeekDay(truncate: true, dateTime: day),
                              size: 11.0,
                              colour: selected ? Colors.white70 : palette.textSecondary,
                            ),
                            const SizedBox(height: 4),
                            BetterText(
                              text: '${day.day}',
                              size: 15.0,
                              weight: 600,
                              colour: selected ? Colors.white : palette.textPrimary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }(),
            ],
          ],
        ),
        const SizedBox(height: 14),

        // Selected client & duration banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: palette.secondary,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BetterText(
                text: currentAccount.t(_visitPurpose),
                size: 15.0,
                weight: 600,
                colour: palette.textPrimary,
              ),
              const SizedBox(height: 2),
              BetterText(
                text: '${targetProfile.name} · ${_lengthLabel(_durationMinutes)}',
                size: 13.0,
                colour: palette.textSecondary,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Client selector
        if (widget.profiles.isNotEmpty) ...[
          BetterText(
            text: currentAccount.t('medication_reminder_patient'),
            size: 13.0,
            weight: 600,
            colour: palette.textPrimary,
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            initialValue: _selectedProfileId,
            dropdownColor: palette.background,
            decoration: themedInputDecoration(),
            items: widget.profiles
                .map(
                  (p) => DropdownMenuItem(
                    value: p.id,
                    child: BetterText(text: p.name, colour: palette.textPrimary),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val != null) setState(() => _selectedProfileId = val);
            },
          ),
          const SizedBox(height: 12),
        ],

        // Visit purpose & length
        BetterText(
          text: currentAccount.t('appointment_type'),
          size: 13.0,
          weight: 600,
          colour: palette.textPrimary,
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _visitPurpose,
          dropdownColor: palette.background,
          decoration: themedInputDecoration(),
          items: AppLocalizations.appointmentTypeKeys
              .map(
                (key) => DropdownMenuItem(
                  value: key,
                  child: BetterText(text: currentAccount.t(key), colour: palette.textPrimary),
                ),
              )
              .toList(),
          onChanged: (val) {
            if (val != null) setState(() => _visitPurpose = val);
          },
        ),
        const SizedBox(height: 12),
        BetterText(
          text: currentAccount.t('appointment_length'),
          size: 13.0,
          weight: 600,
          colour: palette.textPrimary,
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<int>(
          initialValue: _durationMinutes,
          dropdownColor: palette.background,
          decoration: themedInputDecoration(),
          items: _lengthOptions
              .map(
                (mins) => DropdownMenuItem(
                  value: mins,
                  child: BetterText(text: _lengthLabel(mins), colour: palette.textPrimary),
                ),
              )
              .toList(),
          onChanged: (val) {
            if (val != null) setState(() => _durationMinutes = val);
          },
        ),
        const SizedBox(height: 12),
        BetterText(
          text: currentAccount.t('appointment_reason'),
          size: 13.0,
          weight: 600,
          colour: palette.textPrimary,
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _reasonController,
          style: themedTextStyle(colour: palette.textPrimary),
          decoration: themedInputDecoration(hintText: currentAccount.t('appointment_reason_hint')),
        ),
        const SizedBox(height: 12),
        BetterText(
          text: currentAccount.t('notes_optional'),
          size: 13.0,
          weight: 600,
          colour: palette.textPrimary,
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _notesController,
          minLines: 2,
          maxLines: 3,
          style: themedTextStyle(colour: palette.textPrimary),
          decoration: themedInputDecoration(hintText: currentAccount.t('booking_notes_hint')),
        ),
        const SizedBox(height: 18),

        BetterText(
          text: currentAccount.t('open_booking_times'),
          size: 18.0,
          weight: 700,
          colour: palette.textPrimary,
        ),
        const SizedBox(height: 10),

        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: widget.openSlots.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.35,
          ),
          itemBuilder: (context, index) {
            final slot = widget.openSlots[index];
            final isSelected = _selectedSlot == slot;
            return OutlinedButton(
              onPressed: () => setState(() => _selectedSlot = slot),
              style: OutlinedButton.styleFrom(
                backgroundColor: isSelected ? palette.primary : palette.background,
                side: BorderSide(
                  color: isSelected ? palette.primary : palette.smoke,
                  width: 1.2,
                ),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
              ),
              child: BetterText(
                text: formatTimeString(slot),
                size: 14.0,
                weight: 600,
                colour: isSelected ? Colors.white : palette.textPrimary,
              ),
            );
          },
        ),
        if (_selectedSlot != null) ...[
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
            decoration: BoxDecoration(
              color: palette.secondary,
              borderRadius: BorderRadius.circular(12.0),
            ),
            child: BetterText(
              text: '${currentAccount.t('selected')}: ${formatTimeString(_selectedSlot!)}–${formatTimeString(_formatEndTime(_selectedSlot!, _durationMinutes))}',
              size: 14.0,
              weight: 600,
              colour: palette.primary,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _isSubmitting ? null : _submitBooking,
              style: FilledButton.styleFrom(
                backgroundColor: palette.primary,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
              ),
              child: BetterText(
                text: '${currentAccount.t('book_this_time')} · ${formatTimeString(_selectedSlot!)}',
                size: 15.0,
                weight: 600,
                colour: Colors.white,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  int _offset = 0;
  int _selectedDay = DateTime.now().day;
  final String _selectedSlotTime = '09:00';

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final targetDate = DateTime(now.year, now.month + _offset, 1);

    final daysInCurrentMonth = DateTime(targetDate.year, targetDate.month + 1, 0).day;
    if (_selectedDay > daysInCurrentMonth) {
      _selectedDay = daysInCurrentMonth;
    }

    final selectedDateTime = DateTime(targetDate.year, targetDate.month, _selectedDay);
    final availableSlots = getAvailableStaffSlotsForDate(selectedDateTime);
    final effectiveSlotTime = availableSlots.isEmpty
        ? _selectedSlotTime
        : (availableSlots.contains(_selectedSlotTime) ? _selectedSlotTime : availableSlots.first);

    final bool isPastDate = selectedDateTime.isBefore(DateTime(now.year, now.month, now.day));
    final bool hasClinicLinked = currentAccount.clinicId.isNotEmpty;

    return ResponsiveNavigationScaffold(
      currentPage: 'calendar',
      title: currentAccount.t('calendar'),
      body: StreamBuilder<List<BookedSlot>>(
        stream: FirestoreService.streamBookedSlots(),
        builder: (context, slotsSnapshot) {
          final allBookedSlots = slotsSnapshot.data ?? [];
          final clinicBookedSlots = !hasClinicLinked
              ? <BookedSlot>[]
              : allBookedSlots
                  .where((s) => s.clinicId == currentAccount.clinicId || s.clinicId.isEmpty)
                  .toList();

          final openSlotsForDay = availableSlots.where((slot) {
            final parts = slot.split(':').map(int.parse).toList();
            final start = DateTime(
              selectedDateTime.year,
              selectedDateTime.month,
              selectedDateTime.day,
              parts[0],
              parts[1],
            );
            return !clinicBookedSlots.any((s) => s.overlaps(start, const Duration(minutes: 30)));
          }).toList();
          final bool showChooseTimeSection = !isPastDate && openSlotsForDay.isNotEmpty;

          return StreamBuilder<List<Appointment>>(
            stream: FirestoreService.streamAllAppointments(),
            builder: (context, apptSnapshot) {
              final rawAppointments = apptSnapshot.data ?? [];
              final appointments = !hasClinicLinked
                  ? <Appointment>[]
                  : rawAppointments
                      .where((a) => a.clinicId == currentAccount.clinicId || a.clinicId.isEmpty)
                      .toList();

              final dayAppointments = appointments.where((a) =>
                  a.dateTime.year == selectedDateTime.year &&
                  a.dateTime.month == selectedDateTime.month &&
                  a.dateTime.day == selectedDateTime.day).toList();

              return StreamBuilder<List<UserProfile>>(
                stream: FirestoreService.streamAllProfilesForStaff(),
                builder: (context, profileSnapshot) {
                  final streamedProfiles = (profileSnapshot.data != null && profileSnapshot.data!.isNotEmpty)
                      ? profileSnapshot.data!
                      : currentAccount.profiles;
                  // Staff should book for patients, not for their own staff/admin profile.
                  final patientProfiles = streamedProfiles.where((p) => p.accountId != currentAccount.id).toList();
                  final allProfiles = patientProfiles.isNotEmpty ? patientProfiles : streamedProfiles;

                  final calendarPanel = Container(
                padding: const EdgeInsets.all(18.0),
                decoration: cfCardDecoration(),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          BetterText(
                            text: '${getMonth(dateTime: targetDate)} ${targetDate.year}',
                            size: 18.0,
                            weight: 600,
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                onPressed: () {
                                  setState(() {
                                    _offset -= 1;
                                    _selectedDay = 1;
                                  });
                                },
                                icon: Icon(Icons.keyboard_arrow_left, color: currentAccount.palette.textPrimary),
                              ),
                              IconButton(
                                onPressed: () {
                                  setState(() {
                                    _offset += 1;
                                    _selectedDay = 1;
                                  });
                                },
                                icon: Icon(Icons.keyboard_arrow_right, color: currentAccount.palette.textPrimary),
                              ),
                            ],
                          ),
                        ],
                      ),
                      MonthCalendarView(
                        offset: _offset,
                        selectedDay: _selectedDay,
                        appointments: appointments,
                        onDaySelected: (day) {
                          setState(() {
                            _selectedDay = day;
                          });
                        },
                      ),
                      const SizedBox(height: 8.0),
                      Wrap(
                        spacing: 12.0,
                        runSpacing: 4.0,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              BetterText(text: '● ', size: 12.0, colour: currentAccount.palette.primary),
                              BetterText(text: currentAccount.t('booked_appointment'), size: 12.0, colour: currentAccount.palette.textSecondary),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              BetterText(text: '○ ', size: 12.0, colour: currentAccount.palette.textSecondary),
                              BetterText(text: currentAccount.t('open_booking_times'), size: 12.0, colour: currentAccount.palette.textSecondary),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
              );

                  final dayDetailsPanel = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BetterText(
                        text: '${getWeekDay(dateTime: selectedDateTime)}, ${getMonth(dateTime: selectedDateTime)} $_selectedDay',
                        size: 20.0,
                        weight: 600,
                      ),
                      if (dayAppointments.isNotEmpty) ...[
                        const SizedBox(height: 8.0),
                        for (final appt in dayAppointments)
                          Container(
                            margin: const EdgeInsets.only(bottom: 8.0),
                            padding: const EdgeInsets.all(12.0),
                            decoration: BoxDecoration(
                              border: Border.all(color: currentAccount.palette.primary, width: 1.2),
                              borderRadius: BorderRadius.circular(12.0),
                              color: currentAccount.palette.secondary,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      BetterText(
                                        text: '${formatDateTimeTime(appt.dateTime)} • ${appt.clientName}',
                                        weight: 600,
                                        size: 14.0,
                                        colour: currentAccount.palette.textPrimary,
                                      ),
                                      BetterText(
                                        text: '${currentAccount.translateAppointmentType(appt.description)} (${appt.formattedDuration}) · ${currentAccount.translateStatus(appt.status)}',
                                        size: 12.0,
                                        colour: currentAccount.palette.textSecondary,
                                      ),
                                      if (appt.reason.isNotEmpty)
                                        BetterText(
                                          text: currentAccount.t('reason_label', replacements: [appt.reason]),
                                          size: 12.0,
                                          colour: currentAccount.palette.textSecondary,
                                        ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                  onPressed: () async {
                                    await FirestoreService.cancelAppointment(appt.id);
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(currentAccount.t('appointment_cancelled'))),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                      ],
                      if (availableSlots.isEmpty) ...[
                        const SizedBox(height: 4.0),
                        BetterText(
                          text: currentAccount.t('no_times_available'),
                          size: 13.0,
                          colour: Colors.red,
                        ),
                      ],
                      if (showChooseTimeSection)
                        StaffChooseTimeSection(
                          selectedDate: selectedDateTime,
                          initialSlot: openSlotsForDay.contains(effectiveSlotTime)
                              ? effectiveSlotTime
                              : openSlotsForDay.first,
                          openSlots: openSlotsForDay,
                          profiles: allProfiles,
                          onDateSelected: (day) {
                            setState(() {
                              _offset = (day.year - now.year) * 12 + (day.month - now.month);
                              _selectedDay = day.day;
                            });
                          },
                        ),
                    ],
                  );

                  return GestureDetector(
                    onHorizontalDragEnd: (details) => navigateBySwipe(context, 'calendar', details),
                    child: SingleChildScrollView(
                      child: ResponsivePageContainer(
                        maxWidth: 1120,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!hasClinicLinked)
                              Container(
                                margin: const EdgeInsets.only(bottom: 16.0),
                                padding: const EdgeInsets.all(14.0),
                                decoration: BoxDecoration(
                                  color: currentAccount.palette.secondary,
                                  borderRadius: BorderRadius.circular(12.0),
                                  border: Border.all(color: currentAccount.palette.primary, width: 1.5),
                                ),
                                child: BetterText(
                                  text: '${currentAccount.t('no_clinic_assigned')} ${currentAccount.t('join_clinic_prompt')}',
                                  size: 13.0,
                                  weight: 600,
                                  colour: currentAccount.palette.textPrimary,
                                ),
                              ),
                            Opacity(
                              opacity: hasClinicLinked ? 1.0 : 0.4,
                              child: AbsorbPointer(
                                absorbing: !hasClinicLinked,
                                child: ResponsiveTwoColumn(
                                  leftFlex: 5,
                                  rightFlex: 6,
                                  gap: 24.0,
                                  left: calendarPanel,
                                  right: dayDetailsPanel,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}