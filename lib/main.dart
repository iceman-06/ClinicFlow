import 'dart:math';

import 'package:clinicflow/firebase_options.dart';
import 'package:clinicflow/models/account.dart';
import 'package:clinicflow/models/clinic.dart';
import 'package:clinicflow/models/translation.dart';
import 'package:clinicflow/pages/client/home_page.dart' as client_home;
import 'package:clinicflow/pages/staff/home_page.dart' as staff_home;
import 'package:clinicflow/services/firestore_service.dart';
import 'package:clinicflow/widgets/common_widgets.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/semantics.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Accessibility: on the web, expose the app to screen readers (and keyboard/assistive tools)
  // right away, instead of requiring users to find Flutter's hidden "Enable accessibility" button.
  if (kIsWeb) {
    SemanticsBinding.instance.ensureSemantics();
  }
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  loadDefaultAccount();
  runApp(const ClinicFlowApp());
}

class ClinicFlowApp extends StatelessWidget {
  const ClinicFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: appSettingsNotifier,
      builder: (context, _, _) {
        final palette = currentAccount.palette;
        final bool dyslexia = currentAccount.dyslexiaFriendly;

        final rawTheme = ThemeData(
          scaffoldBackgroundColor: palette.background,
          colorScheme: ColorScheme.fromSeed(
            seedColor: palette.primary,
            brightness: palette.isDark ? Brightness.dark : Brightness.light,
          ),
        );

        final normalizedTextTheme = Typography.material2021()
            .englishLike
            .merge(rawTheme.textTheme);

        final baseTheme = rawTheme.copyWith(
          textTheme: normalizedTextTheme,
        );

        return MaterialApp(
          title: 'ClinicFlow',
          debugShowCheckedModeBanner: false,
          theme: dyslexia
              ? baseTheme.copyWith(
                  textTheme: normalizedTextTheme
                      .apply(fontSizeDelta: 1.5)
                      .copyWith(
                        bodyMedium: normalizedTextTheme.bodyMedium?.copyWith(
                          fontSize: 14.0 + 1.5,
                          letterSpacing: 0.85,
                          wordSpacing: 2.2,
                          height: 1.45,
                        ),
                        bodyLarge: normalizedTextTheme.bodyLarge?.copyWith(
                          fontSize: 16.0 + 1.5,
                          letterSpacing: 0.85,
                          wordSpacing: 2.2,
                          height: 1.45,
                        ),
                      ),
                )
              : baseTheme,
          home: const AuthPage(),
        );
      },
    );
  }
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  static const String _defaultAdminEmail = 'admin@clinicflow.app';
  static const String _defaultAdminPassword = 'ClinicFlowAdmin2026!';

  static const List<String> _firstNames = [
    'Alex', 'Maya', 'Liam', 'Chloe', 'Noah', 'Sophie',
    'Ethan', 'Claire', 'Lucas', 'Emma', 'Owen', 'Hannah',
  ];
  static const List<String> _lastNames = [
    'Tremblay', 'Patel', 'Gagnon', 'Martin', 'Roy', 'Lee',
    'Bouchard', 'Wilson', 'Cote', 'Anderson', 'Nguyen', 'Clark',
  ];

  bool _isLogin = true;
  bool _isStaffAdminSignIn = false;
  bool _isLoading = false;
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    loadDefaultAccount();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  bool _isValidEmail(String email) {
    return RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email);
  }

  String _mapAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return currentAccount.t('error_invalid_credentials');
      case 'email-already-in-use':
        return currentAccount.t('error_email_in_use');
      case 'weak-password':
        return currentAccount.t('error_password_length');
      case 'invalid-email':
        return currentAccount.t('error_valid_email');
      case 'too-many-requests':
        return currentAccount.t('error_too_many_requests');
      default:
        return 'Auth error (${e.code}): ${e.message ?? currentAccount.t('error_auth_generic')}';
    }
  }

  Future<void> _submit() async {
    if (_isLoading) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final name = _nameController.text.trim();

    if (!_isValidEmail(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(currentAccount.t('error_valid_email'))),
      );
      return;
    }

    if (!_isLogin) {
      if (name.split(RegExp(r'\s+')).length < 2) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(currentAccount.t('error_name_two_words'))),
        );
        return;
      }
      if (password.length < 6) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(currentAccount.t('error_password_length'))),
        );
        return;
      }
    } else {
      if (password.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(currentAccount.t('error_password_required'))),
        );
        return;
      }
    }

    setState(() {
      _isLoading = true;
    });

    try {
      UserCredential credential;
      if (_isLogin) {
        credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        credential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        if (name.isNotEmpty) {
          await credential.user?.updateDisplayName(name);
          await credential.user?.reload();
        }
      }

      final user = FirebaseAuth.instance.currentUser ?? credential.user;
      if (user != null) {
        await FirestoreService.loadOrCreateAccount(
          user,
          fallbackName: !_isLogin ? name : null,
          fallbackEmail: email,
          defaultRole: _isStaffAdminSignIn ? UserRole.staff : UserRole.patient,
        );
      }

      if (_isStaffAdminSignIn && !currentAccount.isStaff) {
        await FirebaseAuth.instance.signOut();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(currentAccount.t('not_authorized_staff_admin'))),
        );
        return;
      }

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => currentAccount.isStaff ? const staff_home.HomePage() : const client_home.HomePage(),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_mapAuthError(e))),
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Firestore error (${e.code}): ${e.message ?? ''}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// Autofills the Sign Up fields with a realistic sample account instead of auto-creating.
  void _autofillSignUpFields() {
    final rng = Random.secure();
    final first = _firstNames[rng.nextInt(_firstNames.length)];
    final last = _lastNames[rng.nextInt(_lastNames.length)];
    final suffix = 100 + rng.nextInt(9000);
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#';
    final randomPassword = List.generate(12, (_) => chars[rng.nextInt(chars.length)]).join();

    setState(() {
      _nameController.text = '$first $last';
      _emailController.text = '${first.toLowerCase()}.${last.toLowerCase()}$suffix@clinicflow.app';
      _passwordController.text = randomPassword;
    });
  }

  /// Logs into the default staff admin account (admin@clinicflow.app).
  Future<void> _loginAsDefaultAdmin() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
    });

    try {
      UserCredential credential;
      try {
        credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _defaultAdminEmail,
          password: _defaultAdminPassword,
        );
      } on FirebaseAuthException catch (e) {
        if (e.code == 'user-not-found' || e.code == 'invalid-credential') {
          credential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
            email: _defaultAdminEmail,
            password: _defaultAdminPassword,
          );
          await credential.user?.updateDisplayName('Clinic Admin');
          await credential.user?.reload();
        } else {
          rethrow;
        }
      }

      final user = FirebaseAuth.instance.currentUser ?? credential.user;
      if (user != null) {
        await FirestoreService.loadOrCreateAccount(
          user,
          fallbackName: 'Clinic Admin',
          fallbackEmail: _defaultAdminEmail,
          defaultRole: UserRole.admin,
        );
      }

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const staff_home.HomePage(),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_mapAuthError(e))),
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Firestore error (${e.code}): ${e.message ?? ''}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _ensureAdminSignedInForDebug() async {
    if (FirebaseAuth.instance.currentUser != null) return;
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _defaultAdminEmail,
        password: _defaultAdminPassword,
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found' || e.code == 'invalid-credential') {
        final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _defaultAdminEmail,
          password: _defaultAdminPassword,
        );
        await cred.user?.updateDisplayName('Clinic Admin');
      }
    }
  }

  /// Opens the debug clinic menu ONLY when password == 'chud'.
  Future<void> _onGoogleButtonPressed() async {
    if (_passwordController.text.toLowerCase().trim() != 'chud' || _isLoading) {
      return;
    }

    setState(() => _isLoading = true);
    try {
      await _ensureAdminSignedInForDebug();
      final clinics = await FirestoreService.fetchClinics();
      if (!mounted) return;

      final nameCtrl = TextEditingController();
      final specCtrl = TextEditingController(text: 'General practice');
      final addrCtrl = TextEditingController(text: '100 Main Street, Ottawa, ON');
      final phoneCtrl = TextEditingController(text: '613-555-0199');
      final emailCtrl = TextEditingController(text: 'info@newclinic.example');
      final docCtrl = TextEditingController(text: 'Dr Alex Smith - MD');
      final newClinicAdminEmailCtrl = TextEditingController(text: _defaultAdminEmail);
      final existingAdminEmailCtrl = TextEditingController(text: _defaultAdminEmail);
      String selectedClinicId = clinics.isNotEmpty ? clinics.first.id : '';

      showDialog(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Debug: Firebase Clinics & Admin'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Add Clinic to Firebase', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Clinic Name')),
                  TextField(controller: specCtrl, decoration: const InputDecoration(labelText: 'Specialty')),
                  TextField(controller: addrCtrl, decoration: const InputDecoration(labelText: 'Address')),
                  TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone')),
                  TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Clinic Email')),
                  TextField(controller: docCtrl, decoration: const InputDecoration(labelText: 'Doctor Name')),
                  TextField(controller: newClinicAdminEmailCtrl, decoration: const InputDecoration(labelText: 'Admin Account Email')),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: () async {
                      if (nameCtrl.text.trim().isEmpty) return;
                      final id = await FirestoreService.addClinic(
                        Clinic(
                          id: '',
                          name: nameCtrl.text.trim(),
                          specialty: specCtrl.text.trim(),
                          rating: 4.8,
                          reviewCount: 1,
                          hoursStatus: 'Mon–Fri · 08:00–18:00',
                          doctorName: docCtrl.text.trim(),
                          address: addrCtrl.text.trim(),
                          phone: phoneCtrl.text.trim(),
                          email: emailCtrl.text.trim(),
                          location: const LatLng(45.4145, -75.6950),
                          adminEmail: newClinicAdminEmailCtrl.text.trim().toLowerCase(),
                        ),
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Added clinic ($id) to Firebase')),
                      );
                      Navigator.pop(ctx);
                    },
                    child: const Text('Add Clinic to Firebase'),
                  ),
                  const Divider(height: 24),
                  const Text('Set Admin by Email for Existing Clinic', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  if (clinics.isNotEmpty)
                    DropdownButton<String>(
                      value: selectedClinicId,
                      isExpanded: true,
                      items: clinics
                          .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selectedClinicId = val);
                      },
                    ),
                  TextField(
                    controller: existingAdminEmailCtrl,
                    decoration: const InputDecoration(labelText: 'Admin Email'),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: () async {
                      final email = existingAdminEmailCtrl.text.trim().toLowerCase();
                      if (selectedClinicId.isEmpty || email.isEmpty) return;
                      await FirestoreService.setClinicAdminByEmail(selectedClinicId, email);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Set $email as admin for $selectedClinicId')),
                      );
                      Navigator.pop(ctx);
                    },
                    child: const Text('Set Admin Account'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
            ],
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = currentAccount.palette;
    final bool landscape = isLandscapeLayout(context);
    final bool isDefaultButtonEnabled = !_isLogin || _isStaffAdminSignIn;

    final brandAndToggles = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: landscape ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Text(
          'ClinicFlow',
          style: themedTextStyle(
            size: 36,
            weight: 700,
            colour: palette.primary,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: landscape ? WrapAlignment.start : WrapAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: () {
                setState(() => currentAccount.toggleLanguage());
                notifyAppSettingsChanged();
              },
              icon: Icon(Icons.language, color: palette.primary),
              label: BetterText(
                text: currentAccount.language == AppLanguage.english ? 'English' : 'Français',
                size: 13.0,
                colour: palette.textPrimary,
              ),
            ),
            OutlinedButton.icon(
              onPressed: () {
                setState(() => currentAccount.toggleDyslexiaFriendly());
                notifyAppSettingsChanged();
              },
              style: OutlinedButton.styleFrom(
                backgroundColor: currentAccount.dyslexiaFriendly ? palette.secondary : Colors.transparent,
                side: BorderSide(
                  color: currentAccount.dyslexiaFriendly ? palette.primary : palette.smoke,
                  width: currentAccount.dyslexiaFriendly ? 1.5 : 1.0,
                ),
              ),
              icon: Icon(
                Icons.accessibility_new,
                color: currentAccount.dyslexiaFriendly ? palette.primary : palette.textSecondary,
              ),
              label: BetterText(
                text: currentAccount.t('dyslexia_friendly_short'),
                size: 13.0,
                weight: currentAccount.dyslexiaFriendly ? 600 : 400,
                colour: currentAccount.dyslexiaFriendly ? palette.primary : palette.textPrimary,
              ),
            ),
          ],
        ),
      ],
    );

    final formColumn = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(() => _isStaffAdminSignIn = false),
                style: OutlinedButton.styleFrom(
                  backgroundColor: !_isStaffAdminSignIn ? palette.primary : palette.background,
                  side: BorderSide(color: palette.primary),
                ),
                child: BetterText(
                  text: currentAccount.t('patient_sign_in'),
                  colour: !_isStaffAdminSignIn ? Colors.white : palette.textPrimary,
                  weight: 600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(() => _isStaffAdminSignIn = true),
                style: OutlinedButton.styleFrom(
                  backgroundColor: _isStaffAdminSignIn ? palette.primary : palette.background,
                  side: BorderSide(color: palette.primary),
                ),
                child: BetterText(
                  text: currentAccount.t('staff_admin_sign_in'),
                  colour: _isStaffAdminSignIn ? Colors.white : palette.textPrimary,
                  weight: 600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (!_isLogin) ...[
          TextField(
            controller: _nameController,
            style: themedTextStyle(colour: palette.textPrimary),
            decoration: themedInputDecoration(
              labelText: currentAccount.t('name'),
            ),
          ),
          const SizedBox(height: 16),
        ],
        TextField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          style: themedTextStyle(colour: palette.textPrimary),
          decoration: themedInputDecoration(
            labelText: currentAccount.t('email'),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _passwordController,
          obscureText: true,
          style: themedTextStyle(colour: palette.textPrimary),
          decoration: themedInputDecoration(
            labelText: currentAccount.t('password'),
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _isLoading ? null : _submit,
            style: FilledButton.styleFrom(backgroundColor: palette.primary),
            child: _isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : BetterText(
                    text: _isLogin ? currentAccount.t('login') : currentAccount.t('signup'),
                    colour: Colors.white,
                    weight: 600,
                  ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: (_isLoading || !isDefaultButtonEnabled)
                ? null
                : () {
                    if (!_isLogin) {
                      _autofillSignUpFields();
                    } else {
                      _loginAsDefaultAdmin();
                    }
                  },
            style: OutlinedButton.styleFrom(
              backgroundColor: isDefaultButtonEnabled ? Colors.transparent : palette.smoke.withAlpha(80),
              side: BorderSide(
                color: isDefaultButtonEnabled ? palette.textSecondary : palette.smoke,
              ),
            ),
            child: BetterText(
              text: currentAccount.t('default_account'),
              colour: isDefaultButtonEnabled ? palette.textPrimary : palette.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _isLoading ? null : _onGoogleButtonPressed,
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: palette.textSecondary),
            ),
            icon: Icon(Icons.login, color: palette.textPrimary),
            label: BetterText(
              text: currentAccount.t('login_with_google'),
              colour: palette.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: _isLoading
              ? null
              : () {
                  setState(() {
                    _isLogin = !_isLogin;
                  });
                },
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: palette.primary, width: 1.5),
            backgroundColor: palette.secondary.withAlpha(50),
          ),
          child: BetterText(
            text: _isLogin ? currentAccount.t('signup_prompt') : currentAccount.t('login_prompt'),
            colour: palette.primary,
            weight: 700,
          ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: landscape ? 860 : 460),
              child: landscape
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(flex: 4, child: brandAndToggles),
                        const SizedBox(width: 32),
                        Expanded(
                          flex: 6,
                          child: Container(
                            padding: const EdgeInsets.all(20.0),
                            decoration: BoxDecoration(
                              color: palette.background,
                              borderRadius: BorderRadius.circular(14.0),
                              border: Border.all(color: palette.smoke, width: 1.5),
                            ),
                            child: formColumn,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        brandAndToggles,
                        const SizedBox(height: 20),
                        formColumn,
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}