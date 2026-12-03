import 'package:clinicflow/models/account.dart';
import 'package:clinicflow/models/clinic.dart';
import 'package:clinicflow/services/firestore_service.dart';
import 'package:clinicflow/services/geocoding_service.dart';
import 'package:clinicflow/widgets/common_widgets.dart';
import 'package:material_ui/material_ui.dart';

class ClinicManagementPage extends StatefulWidget {
  const ClinicManagementPage({super.key});

  @override
  State<ClinicManagementPage> createState() => _ClinicManagementPageState();
}

class _ClinicManagementPageState extends State<ClinicManagementPage> {
  final TextEditingController _staffEmailController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _specialtyController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _doctorController = TextEditingController();
  final TextEditingController _hoursController = TextEditingController();

  String? _loadedClinicId;
  String? _selectedJoinClinicId;
  DateTime _newOpeningDate = DateTime.now().add(const Duration(days: 1));
  bool _demoBusy = false;
  String _newOpeningTime = '10:00';

  @override
  void dispose() {
    _staffEmailController.dispose();
    _nameController.dispose();
    _specialtyController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _doctorController.dispose();
    _hoursController.dispose();
    super.dispose();
  }

  void _syncControllers(Clinic clinic) {
    if (_loadedClinicId == clinic.id) return;
    _loadedClinicId = clinic.id;
    _nameController.text = clinic.name;
    _specialtyController.text = clinic.specialty;
    _addressController.text = clinic.address;
    _phoneController.text = clinic.phone;
    _emailController.text = clinic.email;
    _doctorController.text = clinic.doctorName;
    _hoursController.text = clinic.hoursStatus;
  }

  Future<void> _saveClinicDetails(Clinic clinic) async {
    final newAddr = _addressController.text.trim();
    var newLoc = clinic.location;
    if (newAddr.isNotEmpty && newAddr != clinic.address) {
      final matches = await GeocodingService.searchAddress(newAddr);
      if (matches.isNotEmpty) {
        newLoc = matches.first.location;
      }
    }
    final updated = clinic.copyWith(
      name: _nameController.text.trim(),
      specialty: _specialtyController.text.trim(),
      address: newAddr,
      phone: _phoneController.text.trim(),
      email: _emailController.text.trim(),
      doctorName: _doctorController.text.trim(),
      hoursStatus: _hoursController.text.trim(),
      location: newLoc,
    );
    await FirestoreService.updateClinic(updated);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(currentAccount.t('clinic_updated'))),
    );
  }

  Future<void> _addStaff(Clinic clinic) async {
    final email = _staffEmailController.text.trim().toLowerCase();
    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(currentAccount.t('error_valid_email'))),
      );
      return;
    }
    await FirestoreService.addStaffToClinic(clinic.id, email);
    _staffEmailController.clear();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(currentAccount.t('staff_added'))),
    );
  }

  Future<void> _removeStaff(Clinic clinic, String email) async {
    await FirestoreService.removeStaffFromClinic(clinic.id, email);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(currentAccount.t('staff_removed'))),
    );
  }

  Future<void> _addOpening(Clinic clinic) async {
    final parts = _newOpeningTime.split(':').map(int.parse).toList();
    final dt = DateTime(
      _newOpeningDate.year,
      _newOpeningDate.month,
      _newOpeningDate.day,
      parts[0],
      parts[1],
    );
    await FirestoreService.addOpening(
      ClinicOpening(
        id: '',
        clinicId: clinic.id,
        dateTime: dt,
        durationMinutes: 30,
      ),
    );
  }

  Future<void> _loadDemoDay(Clinic clinic) async {
    if (_demoBusy) return;
    setState(() => _demoBusy = true);
    try {
      final count = await FirestoreService.seedDemoDay(clinic.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(count == 0
              ? currentAccount.t('demo_day_no_patients')
              : currentAccount.t('demo_day_loaded', replacements: ['$count'])),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _demoBusy = false);
    }
  }

  Future<void> _clearDemoDay(Clinic clinic) async {
    if (_demoBusy) return;
    setState(() => _demoBusy = true);
    try {
      await FirestoreService.clearDemoDay(clinic.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(currentAccount.t('demo_day_cleared'))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _demoBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = currentAccount.palette;
    final bool isAdmin = currentAccount.isAdmin;

    return ResponsiveNavigationScaffold(
      currentPage: 'clinic_management',
      title: currentAccount.t('manage_clinic'),
      body: StreamBuilder<List<Clinic>>(
        stream: FirestoreService.streamClinics(),
        builder: (context, clinicSnap) {
          final clinics = clinicSnap.data ?? const <Clinic>[];
          if (clinicSnap.connectionState == ConnectionState.waiting && clinics.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (clinics.isEmpty) {
            return Center(
              child: BetterText(
                text: currentAccount.t('no_data_yet'),
                size: 15.0,
                colour: palette.textSecondary,
              ),
            );
          }

          final bool hasClinicLinked = currentAccount.clinicId.isNotEmpty;
          final String joinTargetId = (_selectedJoinClinicId != null &&
                  clinics.any((c) => c.id == _selectedJoinClinicId))
              ? _selectedJoinClinicId!
              : clinics.first.id;
          final activeClinicId = hasClinicLinked ? currentAccount.clinicId : joinTargetId;

          final clinic = clinics.firstWhere(
            (c) => c.id == activeClinicId,
            orElse: () => clinics.first,
          );
          if (hasClinicLinked) {
            _syncControllers(clinic);
          }

          final detailsSection = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [

              SettingsSectionHeader(
                title: currentAccount.t('clinic_details'),
                subtitle: clinic.adminEmail.isNotEmpty
                    ? '${currentAccount.t('admin_role')}: ${clinic.adminEmail}'
                    : null,
              ),
              const SizedBox(height: 12.0),
              TextField(
                controller: _nameController,
                enabled: isAdmin,
                style: themedTextStyle(colour: palette.textPrimary),
                decoration: themedInputDecoration(labelText: currentAccount.t('name')),
              ),
              const SizedBox(height: 10.0),
              TextField(
                controller: _specialtyController,
                enabled: isAdmin,
                style: themedTextStyle(colour: palette.textPrimary),
                decoration: themedInputDecoration(labelText: currentAccount.t('specialty')),
              ),
              const SizedBox(height: 10.0),
              TextField(
                controller: _doctorController,
                enabled: isAdmin,
                style: themedTextStyle(colour: palette.textPrimary),
                decoration: themedInputDecoration(labelText: currentAccount.t('lead_doctor')),
              ),
              const SizedBox(height: 10.0),
              TextField(
                controller: _addressController,
                enabled: isAdmin,
                style: themedTextStyle(colour: palette.textPrimary),
                decoration: themedInputDecoration(labelText: currentAccount.t('address')),
              ),
              const SizedBox(height: 10.0),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _phoneController,
                      enabled: isAdmin,
                      style: themedTextStyle(colour: palette.textPrimary),
                      decoration: themedInputDecoration(labelText: currentAccount.t('phone')),
                    ),
                  ),
                  const SizedBox(width: 10.0),
                  Expanded(
                    child: TextField(
                      controller: _hoursController,
                      enabled: isAdmin,
                      style: themedTextStyle(colour: palette.textPrimary),
                      decoration: themedInputDecoration(labelText: currentAccount.t('hours'), hintText: 'e.g. Mon–Fri · 08:00–18:00'),
                    ),
                  ),
                ],
              ),
              if (isAdmin) ...[
                const SizedBox(height: 14.0),
                SizedBox(
                  height: 46,
                  child: FilledButton(
                    onPressed: () => _saveClinicDetails(clinic),
                    style: FilledButton.styleFrom(backgroundColor: palette.primary),
                    child: BetterText(
                      text: currentAccount.t('save'),
                      colour: Colors.white,
                      weight: 600,
                    ),
                  ),
                ),
              ],
            ],
          );

          final staffAndOpeningsSection = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SettingsSectionHeader(title: currentAccount.t('staff_members')),
              const SizedBox(height: 10.0),
              if (isAdmin) ...[
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _staffEmailController,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        style: themedTextStyle(colour: palette.textPrimary),
                        decoration: themedInputDecoration(
                          labelText: currentAccount.t('add_staff_by_email'),
                          hintText: currentAccount.t('staff_email_hint'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10.0),
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed: () => _addStaff(clinic),
                        style: FilledButton.styleFrom(backgroundColor: palette.primary),
                        child: BetterText(
                          text: currentAccount.t('add_staff'),
                          colour: Colors.white,
                          weight: 600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12.0),
              ],
              if (clinic.staffEmails.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14.0),
                  decoration: BoxDecoration(
                    color: palette.secondary,
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  child: BetterText(
                    text: currentAccount.t('no_staff_added'),
                    size: 13.0,
                    colour: palette.textSecondary,
                  ),
                )
              else
                for (final email in clinic.staffEmails)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8.0),
                    padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
                    decoration: BoxDecoration(
                      border: Border.all(color: palette.smoke),
                      borderRadius: BorderRadius.circular(12.0),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.badge_outlined, color: palette.primary, size: 20),
                        const SizedBox(width: 10.0),
                        Expanded(
                          child: BetterText(
                            text: email,
                            size: 14.0,
                            weight: 500,
                            colour: palette.textPrimary,
                          ),
                        ),
                        if (isAdmin)
                          IconButton(
                            icon: const Icon(Icons.person_remove_outlined, color: Colors.red, size: 20),
                            onPressed: () => _removeStaff(clinic, email),
                          ),
                      ],
                    ),
                  ),
              const SizedBox(height: 24.0),
              SettingsSectionHeader(title: currentAccount.t('openings_list')),
              const SizedBox(height: 10.0),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _newOpeningDate,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 90)),
                        );
                        if (picked != null && mounted) {
                          setState(() => _newOpeningDate = picked);
                        }
                      },
                      icon: Icon(Icons.calendar_today, size: 16, color: palette.primary),
                      label: BetterText(
                        text: '${_newOpeningDate.year}-${_newOpeningDate.month.toString().padLeft(2, '0')}-${_newOpeningDate.day.toString().padLeft(2, '0')}',
                        size: 13.0,
                        colour: palette.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  DropdownButton<String>(
                    value: _newOpeningTime,
                    dropdownColor: palette.background,
                    items: const ['09:00', '10:00', '11:00', '13:00', '14:00', '15:00', '16:00']
                        .map((t) => DropdownMenuItem(
                              value: t,
                              child: BetterText(text: formatTimeString(t), colour: palette.textPrimary),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _newOpeningTime = val);
                    },
                  ),
                  const SizedBox(width: 8.0),
                  FilledButton(
                    onPressed: () => _addOpening(clinic),
                    style: FilledButton.styleFrom(backgroundColor: palette.primary),
                    child: BetterText(
                      text: currentAccount.t('add_opening'),
                      colour: Colors.white,
                      size: 13.0,
                      weight: 600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12.0),
              StreamBuilder<List<ClinicOpening>>(
                stream: FirestoreService.streamOpenings(),
                builder: (context, openSnap) {
                  final openings = (openSnap.data ?? [])
                      .where((o) => o.clinicId.isEmpty || o.clinicId == clinic.id)
                      .toList();
                  if (openings.isEmpty) {
                    return BetterText(
                      text: currentAccount.t('no_times_available'),
                      size: 13.0,
                      colour: palette.textSecondary,
                    );
                  }
                  return Column(
                    children: [
                      for (final o in openings)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8.0),
                          padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
                          decoration: BoxDecoration(
                            color: palette.secondary,
                            borderRadius: BorderRadius.circular(12.0),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              BetterText(
                                text: '${o.dateTime.year}-${o.dateTime.month.toString().padLeft(2, '0')}-${o.dateTime.day.toString().padLeft(2, '0')} · ${formatDateTimeTime(o.dateTime)} (${o.durationMinutes} min)',
                                size: 13.0,
                                weight: 500,
                                colour: palette.textPrimary,
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                                onPressed: () => FirestoreService.claimOpening(o.id),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
              if (isAdmin && hasClinicLinked) ...[
                const SizedBox(height: 24.0),
                SettingsSectionHeader(title: currentAccount.t('demo_data')),
                const SizedBox(height: 6.0),
                BetterText(
                  text: currentAccount.t('demo_data_desc'),
                  size: 12.0,
                  colour: palette.textSecondary,
                ),
                const SizedBox(height: 10.0),
                Wrap(
                  spacing: 10.0,
                  runSpacing: 8.0,
                  children: [
                    FilledButton.icon(
                      onPressed: _demoBusy ? null : () => _loadDemoDay(clinic),
                      style: FilledButton.styleFrom(backgroundColor: palette.primary),
                      icon: const Icon(Icons.auto_awesome, size: 16, color: Colors.white),
                      label: BetterText(
                        text: currentAccount.t('load_demo_day'),
                        colour: Colors.white,
                        size: 13.0,
                        weight: 600,
                      ),
                    ),
                    OutlinedButton(
                      onPressed: _demoBusy ? null : () => _clearDemoDay(clinic),
                      child: BetterText(
                        text: currentAccount.t('clear_demo_day'),
                        colour: palette.textPrimary,
                        size: 13.0,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          );

          return GestureDetector(
            onHorizontalDragEnd: (details) => navigateBySwipe(context, 'clinic_management', details),
            child: SingleChildScrollView(
              child: ResponsivePageContainer(
                maxWidth: 1080,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!hasClinicLinked) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 20.0),
                        padding: const EdgeInsets.all(16.0),
                        decoration: BoxDecoration(
                          color: palette.secondary,
                          borderRadius: BorderRadius.circular(12.0),
                          border: Border.all(color: palette.primary, width: 1.5),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            BetterText(
                              text: currentAccount.t('no_clinic_assigned'),
                              size: 16.0,
                              weight: 700,
                              colour: palette.textPrimary,
                            ),
                            const SizedBox(height: 4.0),
                            BetterText(
                              text: currentAccount.t('join_clinic_prompt'),
                              size: 13.0,
                              colour: palette.textSecondary,
                            ),
                            const SizedBox(height: 12.0),
                            DropdownButtonFormField<String>(
                              initialValue: joinTargetId,
                              dropdownColor: palette.background,
                              decoration: themedInputDecoration(labelText: currentAccount.t('select_clinic')),
                              items: clinics
                                  .map((c) => DropdownMenuItem(
                                        value: c.id,
                                        child: BetterText(text: c.name, colour: palette.textPrimary),
                                      ))
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedJoinClinicId = val);
                                }
                              },
                            ),
                            const SizedBox(height: 12.0),
                            FilledButton.icon(
                              onPressed: joinTargetId.isEmpty
                                  ? null
                                  : () async {
                                      await FirestoreService.joinClinicAsStaff(joinTargetId, currentAccount);
                                      if (!context.mounted) return;
                                      setState(() {
                                        _loadedClinicId = null;
                                      });
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(currentAccount.t('joined_clinic_success'))),
                                      );
                                    },
                              style: FilledButton.styleFrom(backgroundColor: palette.primary),
                              icon: const Icon(Icons.group_add_outlined, color: Colors.white),
                              label: BetterText(
                                text: currentAccount.t('request_to_join_clinic'),
                                colour: Colors.white,
                                weight: 600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    Opacity(
                      opacity: hasClinicLinked ? 1.0 : 0.4,
                      child: AbsorbPointer(
                        absorbing: !hasClinicLinked,
                        child: ResponsiveTwoColumn(
                          left: Container(padding: const EdgeInsets.all(20.0), decoration: cfCardDecoration(), child: detailsSection),
                          right: Container(padding: const EdgeInsets.all(20.0), decoration: cfCardDecoration(), child: staffAndOpeningsSection),
                          gap: 28.0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
