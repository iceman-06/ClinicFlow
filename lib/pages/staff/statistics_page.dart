import 'package:clinicflow/models/account.dart';
import 'package:clinicflow/models/clinic.dart';
import 'package:clinicflow/services/firestore_service.dart';
import 'package:clinicflow/widgets/common_widgets.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

class StatisticsPage extends StatefulWidget {
  const StatisticsPage({super.key});

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  String? _selectedClinicIdOverride;

  Widget _statCard({
    required String label,
    required String value,
    required Color accent,
  }) {
    final palette = currentAccount.palette;
    return Container(
      padding: const EdgeInsets.all(14.0),
      decoration: BoxDecoration(
        color: palette.secondary,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: palette.smoke, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BetterText(
            text: value,
            size: 24.0,
            weight: 700,
            colour: accent,
          ),
          const SizedBox(height: 4.0),
          BetterText(
            text: label,
            size: 13.0,
            weight: 500,
            colour: palette.textSecondary,
          ),
        ],
      ),
    );
  }

  Widget _barRow({
    required String label,
    required int count,
    required int total,
    required Color color,
  }) {
    final palette = currentAccount.palette;
    final ratio = total > 0 ? count / total : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: BetterText(
                  text: label,
                  size: 13.0,
                  weight: 500,
                  colour: palette.textPrimary,
                ),
              ),
              BetterText(
                text: '$count (${(ratio * 100).toStringAsFixed(0)}%)',
                size: 13.0,
                weight: 600,
                colour: palette.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: 4.0),
          ClipRRect(
            borderRadius: BorderRadius.circular(4.0),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8.0,
              backgroundColor: palette.smoke.withAlpha(120),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = currentAccount.palette;

    return ResponsiveNavigationScaffold(
      currentPage: 'statistics',
      title: currentAccount.t('clinic_statistics'),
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

          final activeClinicId = _selectedClinicIdOverride ??
              (currentAccount.clinicId.isNotEmpty
                  ? currentAccount.clinicId
                  : clinics.first.id);
          final clinic = clinics.firstWhere(
            (c) => c.id == activeClinicId,
            orElse: () => clinics.first,
          );

          return StreamBuilder<List<Appointment>>(
            stream: FirestoreService.streamAllAppointments(),
            builder: (context, apptSnap) {
              return StreamBuilder<List<UserProfile>>(
                stream: FirestoreService.streamAllProfilesForStaff(),
                builder: (context, profileSnap) {
                  return StreamBuilder<List<ClinicOpening>>(
                    stream: FirestoreService.streamOpenings(),
                    builder: (context, openSnap) {
                      return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                        stream: FirestoreService.waitlistRef.snapshots(),
                        builder: (context, waitlistSnap) {
                          final allAppts = apptSnap.data ?? [];
                          final clinicAppts = allAppts
                              .where((a) => a.clinicId == clinic.id || a.clinicId.isEmpty)
                              .toList();

                          final allProfiles = profileSnap.data ?? [];
                          final connectedPatients = allProfiles
                              .where((p) => p.clinicIds.contains(clinic.id))
                              .length;

                          final openSlots = (openSnap.data ?? [])
                              .where((o) => o.clinicId == clinic.id || o.clinicId.isEmpty)
                              .length;

                          final waitlistCount = (waitlistSnap.data?.docs ?? [])
                              .map((d) => WaitlistEntry.fromMap(d.data(), docId: d.id))
                              .where((w) => w.clinicId == clinic.id || w.clinicId.isEmpty)
                              .length;

                          final total = clinicAppts.length;
                          final doneCount = clinicAppts.where((a) => a.status == 'Done').length;
                          final noShowCount = clinicAppts.where((a) => a.status == 'No-show').length;
                          final completionRate = total > 0 ? ((doneCount / total) * 100).toStringAsFixed(0) : '0';
                          final noShowRate = total > 0 ? ((noShowCount / total) * 100).toStringAsFixed(0) : '0';

                          final statusCounts = <String, int>{};
                          final typeCounts = <String, int>{};
                          for (final a in clinicAppts) {
                            statusCounts[a.status] = (statusCounts[a.status] ?? 0) + 1;
                            final typeLabel = currentAccount.translateAppointmentType(a.description);
                            typeCounts[typeLabel] = (typeCounts[typeLabel] ?? 0) + 1;
                          }

                          final kpiGrid = Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (currentAccount.clinicId.isEmpty && clinics.length > 1) ...[
                                DropdownButtonFormField<String>(
                                  initialValue: clinic.id,
                                  dropdownColor: palette.background,
                                  decoration: themedInputDecoration(labelText: currentAccount.t('select_clinic')),
                                  items: clinics
                                      .map((c) => DropdownMenuItem(
                                            value: c.id,
                                            child: BetterText(text: c.name, colour: palette.textPrimary),
                                          ))
                                      .toList(),
                                  onChanged: (val) {
                                    if (val != null) setState(() => _selectedClinicIdOverride = val);
                                  },
                                ),
                                const SizedBox(height: 16.0),
                              ],
                              BetterText(
                                text: clinic.name,
                                size: 20.0,
                                weight: 700,
                                colour: palette.textPrimary,
                              ),
                              BetterText(
                                text: '${clinic.specialty} · ${clinic.staffEmails.length} ${currentAccount.t('staff_members').toLowerCase()}',
                                size: 13.0,
                                colour: palette.textSecondary,
                              ),
                              const SizedBox(height: 16.0),
                              Row(
                                children: [
                                  Expanded(
                                    child: _statCard(
                                      label: currentAccount.t('total_appointments'),
                                      value: '$total',
                                      accent: palette.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 12.0),
                                  Expanded(
                                    child: _statCard(
                                      label: currentAccount.t('connected_patients'),
                                      value: '$connectedPatients',
                                      accent: palette.primary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12.0),
                              Row(
                                children: [
                                  Expanded(
                                    child: _statCard(
                                      label: currentAccount.t('completion_rate'),
                                      value: '$completionRate%',
                                      accent: const Color.fromARGB(255, 39, 174, 96),
                                    ),
                                  ),
                                  const SizedBox(width: 12.0),
                                  Expanded(
                                    child: _statCard(
                                      label: currentAccount.t('no_show_rate'),
                                      value: '$noShowRate%',
                                      accent: const Color.fromARGB(255, 192, 57, 43),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12.0),
                              Row(
                                children: [
                                  Expanded(
                                    child: _statCard(
                                      label: currentAccount.t('active_waitlist'),
                                      value: '$waitlistCount',
                                      accent: const Color.fromARGB(255, 41, 128, 185),
                                    ),
                                  ),
                                  const SizedBox(width: 12.0),
                                  Expanded(
                                    child: _statCard(
                                      label: currentAccount.t('open_slots'),
                                      value: '$openSlots',
                                      accent: palette.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          );

                          final breakdowns = Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SettingsSectionHeader(title: currentAccount.t('status_breakdown')),
                              const SizedBox(height: 8.0),
                              if (statusCounts.isEmpty)
                                BetterText(
                                  text: currentAccount.t('no_data_yet'),
                                  size: 13.0,
                                  colour: palette.textSecondary,
                                )
                              else
                                for (final entry in statusCounts.entries)
                                  _barRow(
                                    label: currentAccount.translateStatus(entry.key),
                                    count: entry.value,
                                    total: total,
                                    color: entry.key == 'No-show'
                                        ? const Color.fromARGB(255, 192, 57, 43)
                                        : palette.primary,
                                  ),
                              const SizedBox(height: 24.0),
                              SettingsSectionHeader(title: currentAccount.t('appointment_types_breakdown')),
                              const SizedBox(height: 8.0),
                              if (typeCounts.isEmpty)
                                BetterText(
                                  text: currentAccount.t('no_data_yet'),
                                  size: 13.0,
                                  colour: palette.textSecondary,
                                )
                              else
                                for (final entry in typeCounts.entries)
                                  _barRow(
                                    label: entry.key,
                                    count: entry.value,
                                    total: total,
                                    color: const Color.fromARGB(255, 41, 128, 185),
                                  ),
                            ],
                          );

                          return GestureDetector(
                            onHorizontalDragEnd: (details) => navigateBySwipe(context, 'statistics', details),
                            child: SingleChildScrollView(
                              child: ResponsivePageContainer(
                                maxWidth: 1080,
                                child: ResponsiveTwoColumn(
                                  left: kpiGrid,
                                  right: Container(padding: const EdgeInsets.all(20.0), decoration: cfCardDecoration(), child: breakdowns),
                                  gap: 28.0,
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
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
