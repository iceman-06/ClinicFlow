import 'package:clinicflow/models/account.dart';
import 'package:clinicflow/services/firestore_service.dart';
import 'package:clinicflow/widgets/common_widgets.dart';
import 'package:material_ui/material_ui.dart';

class StaffBookingCard extends StatefulWidget {
  final Appointment appointment;
  final Color? statusColor;
  final bool virtualCheckInEnabled;

  const StaffBookingCard({
    super.key,
    required this.appointment,
    this.statusColor,
    this.virtualCheckInEnabled = true,
  });

  @override
  State<StaffBookingCard> createState() => _StaffBookingCardState();
}

class _StaffBookingCardState extends State<StaffBookingCard> {
  static const List<String> _validStatuses = [
    'Upcoming',
    'Confirmed',
    'Checked in',
    'Expected',
    'In progress',
    'No-show',
    'Done',
  ];

  void _showStaffAppointmentPopup(BuildContext context) {
    final dt = widget.appointment.dateTime;
    final startTime = formatDateTimeTime(dt);
    final endTime = widget.appointment.isDurationUnknown
        ? currentAccount.t('unknown_length')
        : formatDateTimeTime(widget.appointment.endDateTime);
    String selectedStatus = _validStatuses.contains(widget.appointment.status)
        ? widget.appointment.status
        : 'Upcoming';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: currentAccount.palette.background,
          title: BetterText(text: currentAccount.t('appointment_details'), weight: 600, size: 18.0, colour: currentAccount.palette.textPrimary),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BetterText(text: currentAccount.t('client_label', replacements: [widget.appointment.clientName]), weight: 600, size: 15.0, colour: currentAccount.palette.textPrimary),
              const SizedBox(height: 8.0),
              BetterText(text: currentAccount.t('time_label', replacements: ['$startTime – $endTime']), size: 14.0, colour: currentAccount.palette.textPrimary),
              const SizedBox(height: 6.0),
              BetterText(text: currentAccount.t('description_label', replacements: [currentAccount.translateAppointmentType(widget.appointment.description)]), size: 14.0, colour: currentAccount.palette.textPrimary),
              if (widget.appointment.reason.isNotEmpty) ...[
                const SizedBox(height: 6.0),
                BetterText(text: currentAccount.t('reason_label', replacements: [widget.appointment.reason]), size: 14.0, colour: currentAccount.palette.textPrimary),
              ],
              if (!widget.virtualCheckInEnabled) ...[
                const SizedBox(height: 8.0),
                Row(
                  children: [
                    const Icon(Icons.info_outline, size: 16, color: Colors.orange),
                    const SizedBox(width: 6.0),
                    Expanded(
                      child: BetterText(
                        text: currentAccount.t('virtual_checkin_disabled_info'),
                        size: 13.0,
                        weight: 600,
                        colour: Colors.orange,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12.0),
              BetterText(text: currentAccount.t('change_status'), weight: 600, size: 13.0, colour: currentAccount.palette.textPrimary),
              const SizedBox(height: 6.0),
              DropdownButton<String>(
                value: selectedStatus,
                dropdownColor: currentAccount.palette.background,
                items: _validStatuses
                    .map((status) => DropdownMenuItem(
                          value: status,
                          child: BetterText(
                            text: currentAccount.translateStatus(status),
                            colour: currentAccount.palette.textPrimary,
                          ),
                        ))
                    .toList(),
                onChanged: (newVal) async {
                  if (newVal != null) {
                    setDialogState(() {
                      selectedStatus = newVal;
                    });
                    await FirestoreService.updateAppointmentStatus(widget.appointment.id, newVal);
                  }
                },
              ),
            ],
          ),
          actionsAlignment: MainAxisAlignment.spaceBetween,
          actions: [
            TextButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await FirestoreService.cancelAppointment(widget.appointment.id);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(currentAccount.t('appointment_cancelled'))),
                );
              },
              child: BetterText(text: currentAccount.t('cancel_appointment'), colour: Colors.red, weight: 600),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: BetterText(text: currentAccount.t('close'), colour: currentAccount.palette.primary, weight: 600),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dt = widget.appointment.dateTime;
    final startTime = formatDateTimeTime(dt);
    final endTime = widget.appointment.isDurationUnknown
        ? currentAccount.t('unknown_length')
        : formatDateTimeTime(widget.appointment.endDateTime);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10.0),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                BetterText(text: startTime, weight: 600, size: 14.0, colour: currentAccount.palette.textPrimary),
                BetterText(
                  text: endTime,
                  size: 14.0,
                  colour: currentAccount.palette.textSecondary,
                ),
              ],
            ),
            const VerticalDivider(
              thickness: 1.5,
              width: 30.0,
              color: Colors.transparent,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  BetterText(text: widget.appointment.clientName, weight: 600, size: 15.0, colour: currentAccount.palette.textPrimary),
                  const SizedBox(height: 2.0),
                  BetterText(
                    text: '${getWeekDay(truncate: true, dateTime: dt)}, ${dt.day} ${getMonth(truncate: true, dateTime: dt)} · ${currentAccount.translateAppointmentType(widget.appointment.description)} · ${widget.appointment.formattedDuration}',
                    size: 12.0,
                    colour: currentAccount.palette.textSecondary,
                  ),
                  if (!widget.virtualCheckInEnabled) ...[
                    const SizedBox(height: 4.0),
                    Row(
                      children: [
                        const Icon(Icons.info_outline, size: 14, color: Colors.orange),
                        const SizedBox(width: 4.0),
                        Expanded(
                          child: BetterText(
                            text: currentAccount.t('virtual_checkin_disabled_info'),
                            size: 11.0,
                            weight: 600,
                            colour: Colors.orange,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            InkWell(
              onTap: () => _showStaffAppointmentPopup(context),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BetterText(
                    text: currentAccount.translateStatus(widget.appointment.status),
                    size: 13.0,
                    weight: 600,
                    colour: widget.statusColor ?? currentAccount.palette.textPrimary,
                  ),
                  const SizedBox(width: 4.0),
                  Icon(Icons.keyboard_arrow_right, size: 20, color: currentAccount.palette.textPrimary),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  void _showSendAnnouncementDialog(BuildContext context) {
    final titleController = TextEditingController();
    final messageController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: currentAccount.palette.background,
        title: BetterText(
          text: currentAccount.t('send_announcement'),
          weight: 600,
          size: 18.0,
          colour: currentAccount.palette.textPrimary,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              style: TextStyle(color: currentAccount.palette.textPrimary),
              decoration: themedInputDecoration(
                labelText: currentAccount.t('announcement_title'),
              ),
            ),
            const SizedBox(height: 12.0),
            TextField(
              controller: messageController,
              minLines: 2,
              maxLines: 4,
              style: TextStyle(color: currentAccount.palette.textPrimary),
              decoration: themedInputDecoration(
                labelText: currentAccount.t('announcement_message'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: BetterText(text: currentAccount.t('cancel'), colour: currentAccount.palette.primary),
          ),
          TextButton(
            onPressed: () async {
              final title = titleController.text.trim();
              final msg = messageController.text.trim();
              if (title.isEmpty || msg.isEmpty) return;
              Navigator.pop(ctx);
              await FirestoreService.sendClinicAnnouncement(
                title: title,
                description: msg,
              );
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(currentAccount.t('announcement_sent'))),
              );
            },
            child: BetterText(text: currentAccount.t('send'), colour: currentAccount.palette.primary, weight: 600),
          ),
        ],
      ),
    );
  }

  void _showMedicationReminderDialog(BuildContext context) {
    final instructionsController = TextEditingController();
    UserProfile? selectedProfile;

    showDialog(
      context: context,
      builder: (ctx) => StreamBuilder<List<UserProfile>>(
        stream: FirestoreService.streamAllProfilesForStaff(),
        builder: (context, snapshot) {
          final profiles = (snapshot.data != null && snapshot.data!.isNotEmpty)
              ? snapshot.data!
              : currentAccount.profiles;
          selectedProfile ??= profiles.isNotEmpty ? profiles.first : null;

          return StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
              backgroundColor: currentAccount.palette.background,
              title: BetterText(
                text: currentAccount.t('add_medication_reminder'),
                weight: 600,
                size: 18.0,
                colour: currentAccount.palette.textPrimary,
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BetterText(
                    text: currentAccount.t('medication_reminder_patient'),
                    size: 13.0,
                    weight: 600,
                    colour: currentAccount.palette.textPrimary,
                  ),
                  DropdownButton<UserProfile>(
                    value: selectedProfile != null && profiles.any((p) => p.id == selectedProfile!.id)
                        ? profiles.firstWhere((p) => p.id == selectedProfile!.id)
                        : (profiles.isNotEmpty ? profiles.first : null),
                    dropdownColor: currentAccount.palette.background,
                    isExpanded: true,
                    items: profiles
                        .map((p) => DropdownMenuItem(
                              value: p,
                              child: BetterText(text: p.name, colour: currentAccount.palette.textPrimary),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setDialogState(() {
                          selectedProfile = val;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12.0),
                  TextField(
                    controller: instructionsController,
                    minLines: 2,
                    maxLines: 4,
                    style: TextStyle(color: currentAccount.palette.textPrimary),
                    decoration: themedInputDecoration(
                      labelText: currentAccount.t('medication_reminder_instructions'),
                      hintText: currentAccount.t('medication_reminder_hint'),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: BetterText(text: currentAccount.t('cancel'), colour: currentAccount.palette.primary),
                ),
                TextButton(
                  onPressed: () async {
                    final instructions = instructionsController.text.trim();
                    if (instructions.isEmpty || selectedProfile == null) return;
                    final target = selectedProfile!;
                    Navigator.pop(ctx);
                    await FirestoreService.sendMedicationReminder(
                      accountId: target.accountId,
                      patientName: target.name,
                      instructions: instructions,
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(currentAccount.t('medication_reminder_sent'))),
                    );
                  },
                  child: BetterText(text: currentAccount.t('send'), colour: currentAccount.palette.primary, weight: 600),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    return ResponsiveNavigationScaffold(
      currentPage: 'home',
      title: currentAccount.t('home'),
      appBarActions: [
        IconButton(
          icon: Icon(Icons.medication_outlined, color: currentAccount.palette.textPrimary),
          tooltip: currentAccount.t('add_medication_reminder'),
          onPressed: () => _showMedicationReminderDialog(context),
        ),
        IconButton(
          icon: Icon(Icons.campaign_outlined, color: currentAccount.palette.textPrimary),
          tooltip: currentAccount.t('send_announcement'),
          onPressed: () => _showSendAnnouncementDialog(context),
        ),
      ],
      body: StreamBuilder<Map<String, bool>>(
        stream: FirestoreService.streamAccountVirtualCheckInMap(),
        builder: (context, vciSnapshot) {
          final virtualCheckInMap = vciSnapshot.data ?? {};
          return StreamBuilder<List<Appointment>>(
            stream: FirestoreService.streamAllAppointments(),
            builder: (context, snapshot) {
              final rawAppointments = snapshot.data ?? [];
              final bool hasClinicLinked = currentAccount.clinicId.isNotEmpty;
              final allAppointments = !hasClinicLinked
                  ? <Appointment>[]
                  : rawAppointments
                      .where((a) => a.clinicId == currentAccount.clinicId || a.clinicId.isEmpty)
                      // Home is "today at a glance": only count today's appointments.
                      .where((a) =>
                          a.dateTime.year == now.year &&
                          a.dateTime.month == now.month &&
                          a.dateTime.day == now.day)
                      .toList();
          final doneCount = allAppointments.where((a) => a.status == 'Done').length;
          final inProgressCount = allAppointments.where((a) => a.status == 'In progress').length;
          final checkedInCount = allAppointments.where((a) => a.status == 'Checked in').length;
          final noShowCount = allAppointments.where((a) => a.status == 'No-show').length;
          final yetToArriveCount = allAppointments
              .where((a) => a.status == 'Upcoming' || a.status == 'Confirmed' || a.status == 'Expected')
              .length;

          final upNext = allAppointments
              .where((a) => a.status == 'Upcoming' || a.status == 'Confirmed' || a.status == 'Expected' || a.status == 'Checked in')
              .toList();
          final onSchedule = allAppointments
              .where((a) => a.status == 'In progress' || a.status == 'No-show' || a.status == 'Done')
              .toList();

          final statusSection = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BetterText(
                text: '${getWeekDay(dateTime: now)}, ${getMonth(dateTime: now)} ${getDay(dateTime: now)}',
                size: 22.0,
                weight: 700,
                colour: currentAccount.palette.textPrimary,
              ),
              const SizedBox(height: 2.0),
              BetterText(
                text: "${(allAppointments.length == 1 ? currentAccount.t('bookings_count_one') : currentAccount.t('bookings_count', replacements: ['${allAppointments.length}']))} · ${currentAccount.t('updated_at', replacements: [getTime()])}",
                size: 12.0,
                colour: currentAccount.palette.textSecondary,
              ),
              const SizedBox(height: 16.0),
              Container(
                padding: const EdgeInsets.all(16.0),
                decoration: BoxDecoration(
                  border: Border.all(color: currentAccount.palette.smoke, width: 1.5),
                  borderRadius: BorderRadius.circular(10.0),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        BetterText(
                          text: currentAccount.t('schedule_status'),
                          weight: 600,
                          size: 16.0,
                          colour: currentAccount.palette.textPrimary,
                        ),
                        BetterText(
                          text: "$yetToArriveCount ${currentAccount.t('yet_to_arrive')}",
                          size: 12.0,
                          colour: currentAccount.palette.textSecondary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12.0),
                    Wrap(
                      spacing: 20.0,
                      runSpacing: 12.0,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            BetterText(
                              text: '$doneCount',
                              size: 22.0,
                              weight: 700,
                              colour: currentAccount.palette.primary,
                            ),
                            const SizedBox(height: 2.0),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                BetterText(text: '● ', colour: currentAccount.palette.primary, size: 10.0),
                                BetterText(text: currentAccount.t('done'), size: 12.0, colour: currentAccount.palette.textSecondary),
                              ],
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            BetterText(
                              text: '$inProgressCount',
                              size: 22.0,
                              weight: 700,
                              colour: const Color.fromARGB(255, 41, 128, 185),
                            ),
                            const SizedBox(height: 2.0),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const BetterText(text: '● ', colour: Color.fromARGB(255, 41, 128, 185), size: 10.0),
                                BetterText(text: currentAccount.t('in_progress'), size: 12.0, colour: currentAccount.palette.textSecondary),
                              ],
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            BetterText(
                              text: '$checkedInCount',
                              size: 22.0,
                              weight: 700,
                              colour: currentAccount.palette.textPrimary,
                            ),
                            const SizedBox(height: 2.0),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                BetterText(text: '● ', colour: currentAccount.palette.textPrimary, size: 10.0),
                                BetterText(text: currentAccount.t('checked_in'), size: 12.0, colour: currentAccount.palette.textSecondary),
                              ],
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            BetterText(
                              text: '$noShowCount',
                              size: 22.0,
                              weight: 700,
                              colour: const Color.fromARGB(255, 192, 57, 43),
                            ),
                            const SizedBox(height: 2.0),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const BetterText(text: '● ', colour: Color.fromARGB(255, 192, 57, 43), size: 10.0),
                                BetterText(text: currentAccount.t('no_show'), size: 12.0, colour: currentAccount.palette.textSecondary),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );

          final listsSection = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  BetterText(
                    text: currentAccount.t('up_next'),
                    size: 18.0,
                    weight: 600,
                    colour: currentAccount.palette.textPrimary,
                  ),
                  BetterText(
                    text: (upNext.length == 1 ? currentAccount.t('bookings_count_one') : currentAccount.t('bookings_count', replacements: ['${upNext.length}'])),
                    size: 12.0,
                    colour: currentAccount.palette.textSecondary,
                  ),
                ],
              ),
              Divider(thickness: 1.0, color: currentAccount.palette.smoke, height: 16.0),
              if (snapshot.connectionState == ConnectionState.waiting && allAppointments.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16.0),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (upNext.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12.0),
                  child: BetterText(
                    text: currentAccount.t('no_upcoming_booking'),
                    colour: currentAccount.palette.textSecondary,
                  ),
                )
              else
                for (final appt in upNext)
                  StaffBookingCard(
                    appointment: appt,
                    statusColor: appt.status == 'Checked in'
                        ? currentAccount.palette.primary
                        : const Color.fromARGB(255, 120, 120, 120),
                  ),
              const SizedBox(height: 24.0),
              BetterText(
                text: currentAccount.t('on_the_schedule'),
                size: 18.0,
                weight: 600,
                colour: currentAccount.palette.textPrimary,
              ),
              Divider(thickness: 1.0, color: currentAccount.palette.smoke, height: 16.0),
              if (onSchedule.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12.0),
                  child: BetterText(
                    text: currentAccount.t('nothing_on_schedule'),
                    colour: currentAccount.palette.textSecondary,
                  ),
                ),
              for (final appt in onSchedule)
                StaffBookingCard(
                  appointment: appt,
                  statusColor: appt.status == 'No-show'
                      ? const Color.fromARGB(255, 192, 57, 43)
                      : currentAccount.palette.primary,
                ),
              const SizedBox(height: 24.0),
            ],
          );

          return GestureDetector(
            onHorizontalDragEnd: (details) => navigateBySwipe(context, 'home', details),
            child: SingleChildScrollView(
              child: ResponsivePageContainer(
                maxWidth: 1080,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!hasClinicLinked)
                      Container(
                        margin: const EdgeInsets.only(bottom: 16.0),
                        padding: const EdgeInsets.all(14.0),
                        decoration: BoxDecoration(
                          color: currentAccount.palette.secondary,
                          borderRadius: BorderRadius.circular(10.0),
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
                          left: statusSection,
                          right: listsSection,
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
      ),
    );
  }
}