import 'package:clinicflow/models/account.dart';
import 'package:clinicflow/models/translation.dart';
import 'package:clinicflow/services/firestore_service.dart';
import 'package:clinicflow/widgets/common_widgets.dart';
import 'package:material_ui/material_ui.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {

  void _switchLanguage() {
    setState(() {
      currentAccount.toggleLanguage();
    });
    notifyAppSettingsChanged();
    FirestoreService.saveAccount(currentAccount);
  }

  void _switchTimeFormat() {
    setState(() {
      currentAccount.toggleTimeFormat();
    });
    FirestoreService.saveAccount(currentAccount);
  }

  void _toggleDyslexiaFriendly() {
    setState(() {
      currentAccount.toggleDyslexiaFriendly();
    });
    notifyAppSettingsChanged();
    FirestoreService.saveAccount(currentAccount);
  }

  void _manageContactDetails() {
    final emailController = TextEditingController(text: currentAccount.primaryEmail);
    final phoneController = TextEditingController(text: currentAccount.primaryPhone);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: currentAccount.palette.background,
        title: BetterText(text: currentAccount.t('primary_contact_manage'), weight: 600, size: 18.0, colour: currentAccount.palette.textPrimary),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: emailController,
              style: TextStyle(color: currentAccount.palette.textPrimary),
              decoration: themedInputDecoration(labelText: currentAccount.t('primary_email')),
            ),
            const SizedBox(height: 12.0),
            TextField(
              controller: phoneController,
              style: TextStyle(color: currentAccount.palette.textPrimary),
              decoration: themedInputDecoration(labelText: currentAccount.t('primary_phone')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: BetterText(text: currentAccount.t('cancel'), colour: currentAccount.palette.primary),
          ),
          TextButton(
            onPressed: () {
              final cleanPhone = phoneController.text.replaceAll(RegExp(r'\D'), '');
              if (cleanPhone.length != 10) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(currentAccount.t('error_primary_phone'))),
                );
                return;
              }

              setState(() {
                currentAccount.primaryEmail = emailController.text.trim();
                currentAccount.primaryPhone = '${cleanPhone.substring(0,3)}-${cleanPhone.substring(3,6)}-${cleanPhone.substring(6)}';
              });
              FirestoreService.saveAccount(currentAccount);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(currentAccount.t('primary_contact_updated'))),
              );
            },
            child: BetterText(text: currentAccount.t('save'), colour: currentAccount.palette.primary, weight: 600),
          ),
        ],
      ),
    );
  }

  void _reviewPrivacy() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: currentAccount.palette.background,
        title: BetterText(text: currentAccount.t('privacy_policy'), weight: 600, size: 18.0, colour: currentAccount.palette.textPrimary),
        content: BetterText(
          text: currentAccount.t('privacy_scope_notice'),
          size: 14.0,
          colour: currentAccount.palette.textPrimary,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: BetterText(text: currentAccount.t('close'), colour: currentAccount.palette.primary, weight: 600),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final leftColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionHeader(title: currentAccount.t('your_account')),
        const SizedBox(height: 4.0),
        BetterText(
          text: currentAccount.t(
            'registered_members_summary',
            replacements: [currentAccount.name, '${currentAccount.profiles.length}'],
          ),
          size: 13.0,
          colour: currentAccount.palette.textSecondary,
        ),

        const SizedBox(height: 24.0),
        SettingsSectionHeader(title: currentAccount.t('appointment_preferences')),
        const SizedBox(height: 8.0),
        SettingsTile(
          title: currentAccount.t('email_reminders'),
          trailingText: currentAccount.emailReminders ? currentAccount.t('on') : currentAccount.t('off'),
          onTap: () {
            setState(() {
              currentAccount.emailReminders = !currentAccount.emailReminders;
            });
            FirestoreService.saveAccount(currentAccount);
          },
        ),
        SettingsTile(
          title: currentAccount.t('sms_reminders'),
          trailingText: currentAccount.smsReminders ? currentAccount.t('on') : currentAccount.t('off'),
          onTap: () {
            setState(() {
              currentAccount.smsReminders = !currentAccount.smsReminders;
            });
            FirestoreService.saveAccount(currentAccount);
          },
        ),
        SettingsTile(
          title: currentAccount.t('virtual_check_in'),
          trailingText: currentAccount.virtualCheckInEnabled
              ? currentAccount.t('enabled')
              : currentAccount.t('disabled'),
          onTap: () {
            setState(() {
              currentAccount.virtualCheckInEnabled = !currentAccount.virtualCheckInEnabled;
            });
            FirestoreService.saveAccount(currentAccount);
          },
        ),
        SettingsTile(
          title: currentAccount.t('time_format'),
          trailingText: currentAccount.use24HourTime
              ? currentAccount.t('time_24h')
              : currentAccount.t('time_12h'),
          onTap: _switchTimeFormat,
        ),
      ],
    );

    final rightColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionHeader(title: currentAccount.t('account_type')),
        const SizedBox(height: 8.0),
        SettingsTile(
          title: currentAccount.t('family_profiles'),
          trailingText: "${currentAccount.profiles.length} ${currentAccount.t('members')}",
          onTap: () {},
        ),
        SettingsTile(
          title: currentAccount.t('contact_details'),
          trailingText: currentAccount.t('manage'),
          onTap: _manageContactDetails,
        ),
        SettingsTile(
          title: currentAccount.t('privacy'),
          trailingText: currentAccount.t('review'),
          onTap: _reviewPrivacy,
        ),
        const SizedBox(height: 16.0),
        SettingsSectionHeader(title: currentAccount.t('language')),
        const SizedBox(height: 8.0),
        SettingsTile(
          title: currentAccount.t('language'),
          trailingText: currentAccount.language == AppLanguage.english ? 'English' : 'Français',
          onTap: _switchLanguage,
        ),
        const SizedBox(height: 16.0),
        SettingsSectionHeader(
          title: currentAccount.t('accessibility'),
          subtitle: currentAccount.t('accessibility_subtitle'),
        ),
        const SizedBox(height: 8.0),
        SettingsTile(
          title: currentAccount.t('dyslexia_friendly'),
          trailingText: currentAccount.dyslexiaFriendly ? currentAccount.t('on') : currentAccount.t('off'),
          onTap: _toggleDyslexiaFriendly,
        ),
        const SizedBox(height: 20.0),
        SettingsSectionHeader(
          title: currentAccount.t('colour_theme'),
          subtitle: currentAccount.t('theme_subtitle'),
        ),
        const SizedBox(height: 12.0),
        Wrap(
          spacing: 12.0,
          runSpacing: 12.0,
          children: [
            ThemeCard(
              title: currentAccount.t('theme_coastal'),
              status: currentAccount.theme == 'Coastal'
                  ? currentAccount.t('selected')
                  : currentAccount.t('choose'),
              isSelected: currentAccount.theme == 'Coastal',
              primaryColor: const Color.fromARGB(255, 16, 108, 103),
              secondaryColor: const Color.fromARGB(255, 230, 242, 238),
              onTap: () {
                setState(() {
                  currentAccount.theme = 'Coastal';
                });
                notifyAppSettingsChanged();
                FirestoreService.saveAccount(currentAccount);
              },
            ),
            ThemeCard(
              title: currentAccount.t('theme_dark'),
              status: currentAccount.theme == 'Dark'
                  ? currentAccount.t('selected')
                  : currentAccount.t('choose'),
              isSelected: currentAccount.theme == 'Dark',
              primaryColor: const Color.fromARGB(255, 30, 144, 255),
              secondaryColor: const Color.fromARGB(255, 50, 50, 50),
              onTap: () {
                setState(() {
                  currentAccount.theme = 'Dark';
                });
                notifyAppSettingsChanged();
                FirestoreService.saveAccount(currentAccount);
              },
            ),
            ThemeCard(
              title: currentAccount.t('theme_clay'),
              status: currentAccount.theme == 'Clay'
                  ? currentAccount.t('selected')
                  : currentAccount.t('choose'),
              isSelected: currentAccount.theme == 'Clay',
              primaryColor: const Color.fromARGB(255, 160, 78, 57),
              secondaryColor: const Color.fromARGB(255, 245, 230, 225),
              onTap: () {
                setState(() {
                  currentAccount.theme = 'Clay';
                });
                notifyAppSettingsChanged();
                FirestoreService.saveAccount(currentAccount);
              },
            ),
          ],
        ),
      ],
    );

    return ResponsiveNavigationScaffold(
      currentPage: 'settings',
      title: currentAccount.t('settings'),
      body: GestureDetector(
        onHorizontalDragEnd: (details) => navigateBySwipe(context, 'settings', details),
        child: SingleChildScrollView(
          child: ResponsivePageContainer(
            maxWidth: 980,
            child: ResponsiveTwoColumn(
              left: Container(padding: const EdgeInsets.all(20.0), decoration: cfCardDecoration(), child: leftColumn),
              right: Container(padding: const EdgeInsets.all(20.0), decoration: cfCardDecoration(), child: rightColumn),
              gap: 28.0,
            ),
          ),
        ),
      ),
    );
  }
}