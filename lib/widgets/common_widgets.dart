import 'package:clinicflow/main.dart';
import 'package:clinicflow/models/account.dart';
import 'package:clinicflow/pages/client/calendar_page.dart' as client_calendar;
import 'package:clinicflow/pages/client/home_page.dart' as client_home;
import 'package:clinicflow/pages/client/profiles_page.dart' as client_profiles;
import 'package:clinicflow/pages/client/settings_page.dart' as client_settings;
import 'package:clinicflow/pages/staff/calendar_page.dart' as staff_calendar;
import 'package:clinicflow/pages/staff/home_page.dart' as staff_home;
import 'package:clinicflow/pages/staff/profiles_page.dart' as staff_profiles;
import 'package:clinicflow/pages/staff/clinic_management_page.dart' as staff_clinic;
import 'package:clinicflow/pages/staff/settings_page.dart' as staff_settings;
import 'package:clinicflow/pages/staff/statistics_page.dart' as staff_stats;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

final ValueNotifier<int> appSettingsNotifier = ValueNotifier<int>(0);

void notifyAppSettingsChanged() {
  appSettingsNotifier.value++;
}

bool isLandscapeLayout(BuildContext context) {
  final mq = MediaQuery.of(context);
  return mq.orientation == Orientation.landscape && mq.size.width >= 600;
}

TextStyle themedTextStyle({
  Color? colour,
  double? size,
  int? weight,
  double? height,
}) {
  final bool dyslexia = currentAccount.dyslexiaFriendly;
  final double baseSize = size ?? 14.0;
  final int baseWeight = weight ?? 400;

  return TextStyle(
    fontFamily: 'Poppins',
    color: colour ?? currentAccount.palette.textPrimary,
    fontSize: dyslexia ? baseSize + 1.5 : baseSize,
    fontWeight: FontWeight(dyslexia && baseWeight < 500 ? 500 : baseWeight),
    letterSpacing: dyslexia ? 0.85 : null,
    wordSpacing: dyslexia ? 2.2 : null,
    height: height ?? (dyslexia ? 1.45 : null),
  );
}

class BetterText extends StatelessWidget {
  final String text;
  final double? size;
  final int? weight;
  final Color? colour;
  final TextAlign? align;
  final int? maxLines;
  final TextOverflow? overflow;

  const BetterText({
    super.key,
    required this.text,
    this.size,
    this.weight,
    this.colour,
    this.align,
    this.maxLines,
    this.overflow,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: themedTextStyle(
        colour: colour,
        size: size,
        weight: weight,
      ),
      textAlign: align ?? TextAlign.start,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}

InputDecoration themedInputDecoration({
  String? labelText,
  String? hintText,
}) {
  final palette = currentAccount.palette;
  final dyslexia = currentAccount.dyslexiaFriendly;
  return InputDecoration(
    labelText: labelText,
    hintText: hintText,
    labelStyle: themedTextStyle(colour: palette.textSecondary, size: 14.0),
    hintStyle: themedTextStyle(colour: palette.textSecondary, size: 14.0),
    contentPadding: dyslexia
        ? const EdgeInsets.symmetric(horizontal: 14.0, vertical: 14.0)
        : null,
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12.0),
      borderSide: BorderSide(color: palette.smoke, width: dyslexia ? 1.5 : 1.0),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12.0),
      borderSide: BorderSide(color: palette.primary, width: dyslexia ? 2.0 : 1.5),
    ),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.0)),
  );
}

/// Shared card look: white, thin grey outline, 16px corners.
BoxDecoration cfCardDecoration({Color? colour}) => BoxDecoration(
      color: colour ?? currentAccount.palette.background,
      borderRadius: BorderRadius.circular(16.0),
      border: Border.all(color: currentAccount.palette.smoke, width: 1.0),
    );

/// Soft banner with the floating stethoscope, used at the top of pages.
class CfHeroBanner extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String? subtitle;

  const CfHeroBanner({super.key, required this.eyebrow, required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final palette = currentAccount.palette;
    final bool wide = isLandscapeLayout(context);
    return Container(
      margin: const EdgeInsets.only(top: 6.0, bottom: 14.0),
      padding: EdgeInsets.fromLTRB(wide ? 32.0 : 20.0, wide ? 24.0 : 18.0, wide ? 24.0 : 12.0, wide ? 24.0 : 18.0),
      decoration: BoxDecoration(
        color: palette.secondary,
        borderRadius: BorderRadius.circular(20.0),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BetterText(text: eyebrow.toUpperCase(), size: 12.0, weight: 600, colour: palette.primary),
                const SizedBox(height: 6.0),
                BetterText(text: title, size: wide ? 30.0 : 23.0, weight: 700, colour: palette.textPrimary),
                if (subtitle != null) ...[
                  const SizedBox(height: 6.0),
                  BetterText(text: subtitle!, size: 13.0, colour: palette.textSecondary),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12.0),
          Image.asset(
            'assets/images/stethoscope.png',
            height: wide ? 130.0 : 92.0,
            excludeFromSemantics: true,
          ),
        ],
      ),
    );
  }
}

class ResponsivePageContainer extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;

  const ResponsivePageContainer({
    super.key,
    required this.child,
    this.maxWidth = 1040,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final bool landscape = isLandscapeLayout(context);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: padding ??
              EdgeInsets.symmetric(
                horizontal: landscape ? 24.0 : 16.0,
                vertical: landscape ? 14.0 : 16.0,
              ),
          child: child,
        ),
      ),
    );
  }
}

class ResponsiveTwoColumn extends StatelessWidget {
  final Widget left;
  final Widget right;
  final int leftFlex;
  final int rightFlex;
  final double gap;

  const ResponsiveTwoColumn({
    super.key,
    required this.left,
    required this.right,
    this.leftFlex = 1,
    this.rightFlex = 1,
    this.gap = 24.0,
  });

  @override
  Widget build(BuildContext context) {
    if (!isLandscapeLayout(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          left,
          SizedBox(height: gap),
          right,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: leftFlex, child: left),
        SizedBox(width: gap),
        Expanded(flex: rightFlex, child: right),
      ],
    );
  }
}

class ResponsiveNavigationScaffold extends StatelessWidget {
  final String currentPage;
  final String title;
  final Widget body;
  final List<Widget>? appBarActions;

  const ResponsiveNavigationScaffold({
    super.key,
    required this.currentPage,
    required this.title,
    required this.body,
    this.appBarActions,
  });

  @override
  Widget build(BuildContext context) {
    final palette = currentAccount.palette;
    final bool landscape = isLandscapeLayout(context);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.background,
        elevation: 0,
        toolbarHeight: landscape ? 50 : kToolbarHeight,
        centerTitle: !landscape,
        leadingWidth: 56,
        leading: const HelpMenuButton(),
        title: BetterText(text: title, size: landscape ? 22.0 : 22.0, weight: 700, colour: palette.textPrimary),
        actions: [
          if (appBarActions != null) ...appBarActions!,
          const Padding(padding: EdgeInsets.only(right: 12.0), child: ProfileIconButton()),
        ],
      ),
      body: landscape
          ? Row(
              // Stretch so the side menu and page content start at the top
              // instead of floating in the middle of the screen.
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NavigationSideRail(currentPage: currentPage),
                VerticalDivider(width: 1, thickness: 1, color: palette.smoke),
                Expanded(child: body),
              ],
            )
          : body,
      bottomNavigationBar: landscape ? null : NavigationFooter(currentPage: currentPage),
    );
  }
}

class NavigationSideRail extends StatelessWidget {
  final String currentPage;

  const NavigationSideRail({super.key, required this.currentPage});

  void _goTo(BuildContext context, String pageName) {
    if (currentPage == pageName) return;
    final bool isStaff = currentAccount.isStaff;
    late final Widget page;
    if (pageName == 'home') {
      page = isStaff ? const staff_home.HomePage() : const client_home.HomePage();
    } else if (pageName == 'calendar') {
      page = isStaff ? const staff_calendar.CalendarPage() : const client_calendar.CalendarPage();
    } else if (pageName == 'profiles') {
      page = isStaff ? const staff_profiles.ProfilesPage() : const client_profiles.ProfilesPage();
    } else if (pageName == 'clinic_management') {
      page = const staff_clinic.ClinicManagementPage();
    } else if (pageName == 'statistics') {
      page = const staff_stats.StatisticsPage();
    } else {
      page = isStaff ? const staff_settings.SettingsPage() : const client_settings.SettingsPage();
    }
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (_, _, _) => page,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = currentAccount.palette;
    final items = <(String, IconData, String)>[
      ('home', Icons.home, currentAccount.t('home')),
      ('calendar', Icons.calendar_month, currentAccount.t('calendar')),
      ('profiles', Icons.people, currentAccount.t('profiles')),
      if (currentAccount.isStaff)
        ('clinic_management', Icons.local_hospital_outlined, currentAccount.t('clinic_management')),
      if (currentAccount.isAdmin)
        ('statistics', Icons.bar_chart_outlined, currentAccount.t('statistics')),
      ('settings', Icons.settings, currentAccount.t('settings')),
    ];

    final bool roomy = MediaQuery.of(context).size.width >= 1000;

    if (roomy) {
      return Container(
        width: 224,
        color: palette.background,
        child: SafeArea(
          right: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14.0, 8.0, 14.0, 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(6.0, 4.0, 6.0, 22.0),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: palette.primary,
                          borderRadius: BorderRadius.circular(10.0),
                        ),
                        child: const Icon(Icons.calendar_month, color: Colors.white, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: BetterText(text: 'ClinicFlow', size: 18.0, weight: 700, colour: palette.textPrimary),
                      ),
                    ],
                  ),
                ),
                for (final item in items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3.0),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12.0),
                      onTap: currentPage == item.$1 ? null : () => _goTo(context, item.$1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 11.0, horizontal: 10.0),
                        decoration: BoxDecoration(
                          color: currentPage == item.$1 ? palette.secondary : Colors.transparent,
                          borderRadius: BorderRadius.circular(12.0),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 4,
                              height: 20,
                              decoration: BoxDecoration(
                                color: currentPage == item.$1 ? palette.primary : Colors.transparent,
                                borderRadius: BorderRadius.circular(2.0),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Icon(
                              item.$2,
                              size: 22,
                              color: currentPage == item.$1 ? palette.primary : palette.textSecondary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: BetterText(
                                text: item.$3,
                                size: 14.0,
                                weight: currentPage == item.$1 ? 600 : 400,
                                colour: currentPage == item.$1 ? palette.primary : palette.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      width: 92,
      color: palette.background,
      child: SafeArea(
        right: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 10.0, horizontal: 6.0),
          child: Column(
            children: [
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12.0),
                    onTap: currentPage == item.$1 ? null : () => _goTo(context, item.$1),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 10.0, horizontal: 4.0),
                      decoration: BoxDecoration(
                        color: currentPage == item.$1 ? palette.secondary : Colors.transparent,
                        borderRadius: BorderRadius.circular(12.0),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            item.$2,
                            size: 26,
                            color: currentPage == item.$1 ? palette.primary : palette.textSecondary,
                          ),
                          const SizedBox(height: 4),
                          BetterText(
                            text: item.$3,
                            size: 11.0,
                            weight: currentPage == item.$1 ? 600 : 400,
                            colour: currentPage == item.$1 ? palette.primary : palette.textSecondary,
                            align: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class ProfileIconButton extends StatelessWidget {
  const ProfileIconButton({super.key});

  void _showProfilePopup(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: currentAccount.palette.background,
        title: BetterText(text: currentAccount.t('account_information'), weight: 600, size: 18.0, colour: currentAccount.palette.textPrimary),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BetterText(text: currentAccount.t('account_holder_label', replacements: [currentAccount.name]), size: 14.0, colour: currentAccount.palette.textPrimary),
              const SizedBox(height: 6.0),
              BetterText(text: currentAccount.t('selected_profile', replacements: [currentAccount.activeProfile.name]), size: 14.0, colour: currentAccount.palette.textPrimary),
              const SizedBox(height: 6.0),
              BetterText(text: currentAccount.t('client_id', replacements: [currentAccount.activeProfile.clientId]), size: 14.0, colour: currentAccount.palette.textPrimary),
              const SizedBox(height: 6.0),
              BetterText(text: "${currentAccount.t('account_type')}: ${currentAccount.isAdmin ? currentAccount.t('admin_role') : (currentAccount.isStaff ? currentAccount.t('clinic_staff_member') : currentAccount.t('patient'))}", size: 14.0, colour: currentAccount.palette.textPrimary),
              const SizedBox(height: 6.0),
              BetterText(text: currentAccount.t('primary_email_value', replacements: [currentAccount.primaryEmail]), size: 14.0, colour: currentAccount.palette.textPrimary),
              const SizedBox(height: 6.0),
              BetterText(text: currentAccount.t('primary_phone_value', replacements: [currentAccount.primaryPhone]), size: 14.0, colour: currentAccount.palette.textPrimary),
            ],
          ),
        ),
        actionsAlignment: MainAxisAlignment.spaceBetween,
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await FirebaseAuth.instance.signOut();
              if (!context.mounted) return;
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const AuthPage()),
                (route) => false,
              );
            },
            child: BetterText(text: currentAccount.t('logout'), colour: Colors.red, weight: 600),
          ),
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
    return GestureDetector(
      onTap: () => _showProfilePopup(context),
      child: CircleAvatar(
        backgroundColor: currentAccount.isStaff ? const Color(0xFF1D4ED8) : const Color(0xFF0F766E),
        child: Text(
          currentAccount.initials,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

class HelpMenuButton extends StatelessWidget {
  const HelpMenuButton({super.key});

  static const List<Map<String, String>> menuItems = [
    {
      'value': 'help',
      'label': 'help',
      'url': 'https://sites.google.com/view/clinicflow-/home',
    },
    {
      'value': 'feedback',
      'label': 'feedback',
      'url': 'https://forms.gle/7DEC4k6LXoJmNVrC8',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      color: currentAccount.palette.background,
      tooltip: currentAccount.t('help'),
      icon: Icon(
        Icons.help_outline,
        color: currentAccount.palette.textPrimary,
        size: 24,
      ),
      onSelected: (value) async {
        final item = menuItems.firstWhere(
          (item) => item['value'] == value,
        );

        final uri = Uri.parse(item['url']!);
        await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
      },
      itemBuilder: (_) => menuItems.map((item) {
        return PopupMenuItem<String>(
          value: item['value'],
          child: Text(
            currentAccount.t(item['label']!),
            style: themedTextStyle(colour: currentAccount.palette.textPrimary),
          ),
        );
      }).toList(),
    );
  }
}

void navigateBySwipe(BuildContext context, String currentPage, DragEndDetails details) {
  final velocity = details.primaryVelocity ?? 0;
  if (velocity.abs() < 250) return;
  final pages = <String>[
    'home',
    'calendar',
    'profiles',
    if (currentAccount.isStaff) 'clinic_management',
    if (currentAccount.isAdmin) 'statistics',
    'settings',
  ];
  final index = pages.indexOf(currentPage);
  if (index == -1) return;
  final next = (index + (velocity < 0 ? 1 : -1)).clamp(0, pages.length - 1).toInt();
  if (next == index) return;
  final staff = currentAccount.isStaff;
  late final Widget page;
  if (pages[next] == 'home') {
    page = staff ? const staff_home.HomePage() : const client_home.HomePage();
  } else if (pages[next] == 'calendar') {
    page = staff ? const staff_calendar.CalendarPage() : const client_calendar.CalendarPage();
  } else if (pages[next] == 'profiles') {
    page = staff ? const staff_profiles.ProfilesPage() : const client_profiles.ProfilesPage();
  } else if (pages[next] == 'clinic_management') {
    page = const staff_clinic.ClinicManagementPage();
  } else if (pages[next] == 'statistics') {
    page = const staff_stats.StatisticsPage();
  } else {
    page = staff ? const staff_settings.SettingsPage() : const client_settings.SettingsPage();
  }
  Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => page));
}

class NavigationFooter extends StatelessWidget {
  final String currentPage;

  const NavigationFooter({super.key, required this.currentPage});

  @override
  Widget build(BuildContext context) {
    final bool isStaff = currentAccount.isStaff;
    final palette = currentAccount.palette;

    final bool isHome = currentPage == 'home';
    final bool isCalendar = currentPage == 'calendar';
    final bool isProfiles = currentPage == 'profiles';
    final bool isClinicMgmt = currentPage == 'clinic_management';
    final bool isStats = currentPage == 'statistics';
    final bool isSettings = currentPage == 'settings';
    final double iconSize = isStaff ? 26 : 28;

    void navTo(Widget target) {
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (_, _, _) => target,
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 0),
      decoration: BoxDecoration(
        color: palette.background,
        border: Border(top: BorderSide(color: palette.smoke, width: 1.0)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton(
            onPressed: isHome
                ? null
                : () => navTo(isStaff ? const staff_home.HomePage() : const client_home.HomePage()),
            icon: Icon(Icons.home, color: isHome ? palette.primary : palette.textSecondary),
            tooltip: currentAccount.t('home'),
            iconSize: iconSize,
            style: IconButton.styleFrom(disabledBackgroundColor: palette.secondary),
          ),
          IconButton(
            onPressed: isCalendar
                ? null
                : () => navTo(isStaff ? const staff_calendar.CalendarPage() : const client_calendar.CalendarPage()),
            icon: Icon(Icons.calendar_month, color: isCalendar ? palette.primary : palette.textSecondary),
            tooltip: currentAccount.t('calendar'),
            iconSize: iconSize,
            style: IconButton.styleFrom(disabledBackgroundColor: palette.secondary),
          ),
          IconButton(
            onPressed: isProfiles
                ? null
                : () => navTo(isStaff ? const staff_profiles.ProfilesPage() : const client_profiles.ProfilesPage()),
            icon: Icon(Icons.people, color: isProfiles ? palette.primary : palette.textSecondary),
            tooltip: currentAccount.t('profiles'),
            iconSize: iconSize,
            style: IconButton.styleFrom(disabledBackgroundColor: palette.secondary),
          ),
          if (isStaff)
            IconButton(
              onPressed: isClinicMgmt
                  ? null
                  : () => navTo(const staff_clinic.ClinicManagementPage()),
              icon: Icon(Icons.local_hospital_outlined, color: isClinicMgmt ? palette.primary : palette.textSecondary),
              tooltip: currentAccount.t('clinic_management'),
              iconSize: iconSize,
              style: IconButton.styleFrom(disabledBackgroundColor: palette.secondary),
            ),
          if (currentAccount.isAdmin)
            IconButton(
              onPressed: isStats
                  ? null
                  : () => navTo(const staff_stats.StatisticsPage()),
              icon: Icon(Icons.bar_chart_outlined, color: isStats ? palette.primary : palette.textSecondary),
              tooltip: currentAccount.t('statistics'),
              iconSize: iconSize,
              style: IconButton.styleFrom(disabledBackgroundColor: palette.secondary),
            ),
          IconButton(
            onPressed: isSettings
                ? null
                : () => navTo(isStaff ? const staff_settings.SettingsPage() : const client_settings.SettingsPage()),
            icon: Icon(Icons.settings, color: isSettings ? palette.primary : palette.textSecondary),
            tooltip: currentAccount.t('settings'),
            iconSize: iconSize,
            style: IconButton.styleFrom(disabledBackgroundColor: palette.secondary),
          ),
        ],
      ),
    );
  }
}

class SettingsSectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;

  const SettingsSectionHeader({super.key, required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BetterText(text: title, size: 18.0, weight: 600),
        if (subtitle != null) ...[
          const SizedBox(height: 2.0),
          BetterText(
            text: subtitle!,
            size: 13.0,
            colour: currentAccount.palette.textSecondary,
          ),
        ],
      ],
    );
  }
}

class SettingsTile extends StatelessWidget {
  final String title;
  final String trailingText;
  final VoidCallback? onTap;

  const SettingsTile({
    super.key,
    required this.title,
    required this.trailingText,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool isHighlighted = trailingText == currentAccount.t('on') ||
        trailingText == currentAccount.t('enabled') ||
        trailingText == 'On' ||
        trailingText == 'Enabled' ||
        trailingText == 'English' ||
        trailingText == 'Français' ||
        trailingText == currentAccount.t('time_12h') ||
        trailingText == currentAccount.t('time_24h');

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14.0),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: BetterText(text: title, size: 15.0)),
                const SizedBox(width: 12.0),
                BetterText(
                  text: trailingText,
                  size: 15.0,
                  colour: isHighlighted
                      ? currentAccount.palette.textPrimary
                      : currentAccount.palette.textSecondary,
                ),
              ],
            ),
            const SizedBox(height: 12.0),
            Divider(height: 1.0, thickness: 1.0, color: currentAccount.palette.smoke),
          ],
        ),
      ),
    );
  }
}

class ThemeCard extends StatelessWidget {
  final String title;
  final String status;
  final bool isSelected;
  final Color primaryColor;
  final Color secondaryColor;
  final VoidCallback onTap;

  const ThemeCard({
    super.key,
    required this.title,
    required this.status,
    required this.isSelected,
    required this.primaryColor,
    required this.secondaryColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 105,
        padding: const EdgeInsets.all(10.0),
        decoration: BoxDecoration(
          color: currentAccount.palette.background,
          borderRadius: BorderRadius.circular(12.0),
          border: Border.all(
            color: isSelected ? currentAccount.palette.primary : currentAccount.palette.smoke,
            width: isSelected ? 2.0 : 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 60,
              padding: const EdgeInsets.all(8.0),
              decoration: BoxDecoration(
                color: secondaryColor,
                borderRadius: BorderRadius.circular(8.0),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    height: 10,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: primaryColor,
                      borderRadius: BorderRadius.circular(4.0),
                    ),
                  ),
                  const SizedBox(height: 6.0),
                  Container(
                    height: 6,
                    width: 40,
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: primaryColor,
                      borderRadius: BorderRadius.circular(3.0),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10.0),
            BetterText(text: title, weight: 600, size: 14.0),
            const SizedBox(height: 2.0),
            BetterText(
              text: status,
              size: 12.0,
              colour: isSelected
                  ? currentAccount.palette.primary
                  : currentAccount.palette.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

String getWeekDay({bool truncate = false, DateTime? dateTime}) {
  dateTime ??= DateTime.now();
  if (truncate) {
    switch (dateTime.weekday) {
      case 1: return currentAccount.t('mon');
      case 2: return currentAccount.t('tue');
      case 3: return currentAccount.t('wed');
      case 4: return currentAccount.t('thu');
      case 5: return currentAccount.t('fri');
      case 6: return currentAccount.t('sat');
      case 7: return currentAccount.t('sun');
      default: return 'Err';
    }
  } else {
    switch (dateTime.weekday) {
      case 1: return currentAccount.t('monday');
      case 2: return currentAccount.t('tuesday');
      case 3: return currentAccount.t('wednesday');
      case 4: return currentAccount.t('thursday');
      case 5: return currentAccount.t('friday');
      case 6: return currentAccount.t('saturday');
      case 7: return currentAccount.t('sunday');
      default: return 'Error';
    }
  }
}

String getMonth({bool truncate = false, DateTime? dateTime}) {
  dateTime ??= DateTime.now();
  if (truncate) {
    switch (dateTime.month) {
      case 1: return currentAccount.t('jan');
      case 2: return currentAccount.t('feb');
      case 3: return currentAccount.t('mar');
      case 4: return currentAccount.t('apr');
      case 5: return currentAccount.t('may');
      case 6: return currentAccount.t('jun');
      case 7: return currentAccount.t('jul');
      case 8: return currentAccount.t('aug');
      case 9: return currentAccount.t('sep');
      case 10: return currentAccount.t('oct');
      case 11: return currentAccount.t('nov');
      case 12: return currentAccount.t('dec');
      default: return 'Err';
    }
  } else {
    switch (dateTime.month) {
      case 1: return currentAccount.t('january');
      case 2: return currentAccount.t('february');
      case 3: return currentAccount.t('march');
      case 4: return currentAccount.t('april');
      case 5: return currentAccount.t('may');
      case 6: return currentAccount.t('june');
      case 7: return currentAccount.t('july');
      case 8: return currentAccount.t('august');
      case 9: return currentAccount.t('september');
      case 10: return currentAccount.t('october');
      case 11: return currentAccount.t('november');
      case 12: return currentAccount.t('december');
      default: return 'Error';
    }
  }
}

String getDay({bool suffix = false, DateTime? dateTime}) {
  dateTime ??= DateTime.now();
  if (suffix) {
    final int day = dateTime.day;
    switch (day % 10) {
      case 1: return '${day}st';
      case 2: return '${day}nd';
      case 3: return '${day}rd';
      default: return '${day}th';
    }
  } else {
    return '${dateTime.day}';
  }
}

String getTime({TimeOfDay? timeOfDay}) {
  timeOfDay ??= TimeOfDay.now();
  final minuteStr = '${timeOfDay.minute}'.padLeft(2, '0');
  if (currentAccount.use24HourTime) {
    return "${timeOfDay.hour.toString().padLeft(2, "0")}:$minuteStr";
  }
  final period = timeOfDay.hour >= 12 ? 'PM' : 'AM';
  final hour12 = timeOfDay.hour % 12 == 0 ? 12 : timeOfDay.hour % 12;
  return '$hour12:$minuteStr $period';
}

String formatTimeString(String hhmm) {
  final parts = hhmm.split(':');
  if (parts.length != 2) return hhmm;
  final h = int.tryParse(parts[0]) ?? 9;
  final m = int.tryParse(parts[1]) ?? 0;
  return getTime(timeOfDay: TimeOfDay(hour: h, minute: m));
}

String formatDateTimeTime(DateTime dt) {
  return getTime(timeOfDay: TimeOfDay(hour: dt.hour, minute: dt.minute));
}

String formatEmbedded24HourTimes(String input) {
  if (currentAccount.use24HourTime) return input;
  return input.replaceAllMapped(
    RegExp(r'\b([01]?\d|2[0-3]):([0-5]\d)\b(?!\s*[AP]M\b)', caseSensitive: false),
    (m) => formatTimeString('${m.group(1)}:${m.group(2)}'),
  );
}
