import 'dart:async';
import 'dart:math';

import 'package:clinicflow/firebase_options.dart';
import 'package:clinicflow/models/account.dart';
import 'package:clinicflow/models/clinic.dart';
import 'package:clinicflow/models/translation.dart';
import 'package:clinicflow/pages/client/home_page.dart' as client_home;
import 'package:clinicflow/pages/staff/home_page.dart' as staff_home;
import 'package:clinicflow/services/firestore_service.dart';
import 'package:clinicflow/services/geocoding_service.dart';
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
          fontFamily: 'Poppins',
          scaffoldBackgroundColor: palette.background,
          colorScheme: ColorScheme.fromSeed(
            seedColor: palette.primary,
            brightness: palette.isDark ? Brightness.dark : Brightness.light,
          ),
          // Visual-only styling: rounded 12px buttons, flat cards and
          // dialogs, and no tint on the app bar when scrolling.
          appBarTheme: const AppBarTheme(
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: OutlinedButton.styleFrom(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
            ),
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
            ),
          ),
          cardTheme: CardThemeData(
            elevation: 0,
            color: palette.background,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16.0),
              side: BorderSide(color: palette.smoke),
            ),
          ),
          dialogTheme: DialogThemeData(
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
          ),
        );

        final normalizedTextTheme = Typography.material2021()
            .englishLike
            .merge(rawTheme.textTheme)
            .apply(fontFamily: 'Poppins');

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
  String? _socialUnavailableMessage;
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

    final rawEmail = _emailController.text.trim();
    final rawPassword = _passwordController.text;
    final rawName = _nameController.text.trim();

    if (_isLogin) {
      if (_isStaffAdminSignIn && rawEmail.isEmpty && rawPassword.isEmpty) {
        setState(() {
          _emailController.text = _defaultAdminEmail;
          _passwordController.text = _defaultAdminPassword;
        });
        return;
      }
    } else {
      if (rawName.isEmpty || rawEmail.isEmpty || rawPassword.isEmpty) {
        _autofillEmptySignUpFields();
        return;
      }
    }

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
        try {
          credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
            email: email,
            password: password,
          );
        } on FirebaseAuthException catch (e) {
          if (_isStaffAdminSignIn &&
              email == _defaultAdminEmail &&
              password == _defaultAdminPassword &&
              (e.code == 'user-not-found' || e.code == 'invalid-credential')) {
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
          fallbackName: !_isLogin
              ? name
              : (_isStaffAdminSignIn && email == _defaultAdminEmail ? 'Clinic Admin' : null),
          fallbackEmail: email,
          defaultRole: _isStaffAdminSignIn
              ? (email == _defaultAdminEmail ? UserRole.admin : UserRole.staff)
              : UserRole.patient,
        );
        if (!_isLogin) {
          try {
            await user.sendEmailVerification();
          } catch (_) {}
          await FirestoreService.queueConfirmationEmail(
            toEmail: email,
            subject: 'Welcome to ClinicFlow - Account Confirmation',
            text: 'Hello $name, your ClinicFlow account ($email) has been created.',
            type: 'account_confirmation',
          );
        }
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

  /// Autofills any empty Sign Up fields with random sample values.
  void _autofillEmptySignUpFields() {
    final rng = Random.secure();
    final first = _firstNames[rng.nextInt(_firstNames.length)];
    final last = _lastNames[rng.nextInt(_lastNames.length)];
    final suffix = 100 + rng.nextInt(9000);
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#';
    final randomPassword = List.generate(12, (_) => chars[rng.nextInt(chars.length)]).join();

    setState(() {
      if (_nameController.text.trim().isEmpty) {
        _nameController.text = '$first $last';
      }
      if (_emailController.text.trim().isEmpty) {
        _emailController.text = '${first.toLowerCase()}.${last.toLowerCase()}$suffix@clinicflow.app';
      }
      if (_passwordController.text.isEmpty) {
        _passwordController.text = randomPassword;
      }
    });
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

  void _showSocialUnavailable() {
    setState(() {
      _socialUnavailableMessage = currentAccount.t('social_login_unavailable');
    });
  }

  /// Opens the debug clinic menu ONLY when password == 'chud'; otherwise shows demo-unavailable message.
  Future<void> _onGoogleButtonPressed() async {
    if (_isLoading) return;
    if (_passwordController.text.toLowerCase().trim() != 'chud') {
      _showSocialUnavailable();
      return;
    }
    await _openDebugClinicMenu();
  }

  Future<void> _openDebugClinicMenu() async {
    setState(() {
      _isLoading = true;
      _socialUnavailableMessage = null;
    });
    try {
      await _ensureAdminSignedInForDebug();
      var clinics = await FirestoreService.fetchClinics();
      if (!mounted) return;

      final nameCtrl = TextEditingController();
      final specCtrl = TextEditingController(text: 'General practice');
      final addrCtrl = TextEditingController();
      final phoneCtrl = TextEditingController(text: '613-555-0199');
      final emailCtrl = TextEditingController(text: 'info@newclinic.example');
      final docCtrl = TextEditingController(text: 'Dr Alex Smith - MD');
      final newClinicAdminEmailCtrl = TextEditingController(text: _defaultAdminEmail);
      final existingAdminEmailCtrl = TextEditingController(text: _defaultAdminEmail);

      String selectedClinicId = clinics.isNotEmpty ? clinics.first.id : '';
      final ratingCtrl = TextEditingController(
        text: clinics.isNotEmpty ? clinics.first.rating.toString() : '4.8',
      );
      final reviewsCtrl = TextEditingController(
        text: clinics.isNotEmpty ? clinics.first.reviewCount.toString() : '1',
      );

      LatLng? verifiedLocation;
      List<AddressSuggestion> addrSuggestions = [];
      bool isSearchingAddress = false;
      String? addressError;
      Timer? debounce;

      Future<void> runAddressSearch(String query, StateSetter setDialogState) async {
        if (query.trim().length < 3) {
          setDialogState(() {
            addrSuggestions = [];
            isSearchingAddress = false;
          });
          return;
        }
        setDialogState(() {
          isSearchingAddress = true;
          addressError = null;
        });
        final results = await GeocodingService.searchAddress(query);
        setDialogState(() {
          addrSuggestions = results;
          isSearchingAddress = false;
        });
      }

      await showDialog(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Debug: Firebase Clinics & Admin'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Add Clinic to Firebase', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Clinic Name')),
                    TextField(controller: specCtrl, decoration: const InputDecoration(labelText: 'Specialty')),
                    TextField(
                      controller: addrCtrl,
                      decoration: InputDecoration(
                        labelText: 'Address (verified on map)',
                        hintText: 'e.g. 75 Laurier Ave E, Ottawa, ON',
                        suffixIcon: isSearchingAddress
                            ? const Padding(
                                padding: EdgeInsets.all(12.0),
                                child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                              )
                            : IconButton(
                                icon: Icon(
                                  verifiedLocation != null ? Icons.verified : Icons.search,
                                  color: verifiedLocation != null ? Colors.green : null,
                                ),
                                tooltip: 'Verify address',
                                onPressed: () => runAddressSearch(addrCtrl.text, setDialogState),
                              ),
                      ),
                      onChanged: (val) {
                        verifiedLocation = null;
                        addressError = null;
                        debounce?.cancel();
                        debounce = Timer(const Duration(milliseconds: 450), () {
                          runAddressSearch(val, setDialogState);
                        });
                      },
                    ),
                    if (verifiedLocation != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Verified (${verifiedLocation!.latitude.toStringAsFixed(4)}, ${verifiedLocation!.longitude.toStringAsFixed(4)})',
                          style: const TextStyle(color: Colors.green, fontSize: 12),
                        ),
                      ),
                    if (addressError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          addressError!,
                          style: const TextStyle(color: Colors.red, fontSize: 12),
                        ),
                      ),
                    if (addrSuggestions.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        constraints: const BoxConstraints(maxHeight: 150),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: addrSuggestions.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final sug = addrSuggestions[i];
                            return ListTile(
                              dense: true,
                              title: Text(sug.displayName, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                              onTap: () {
                                setDialogState(() {
                                  addrCtrl.text = sug.displayName;
                                  verifiedLocation = sug.location;
                                  addrSuggestions = [];
                                  addressError = null;
                                });
                              },
                            );
                          },
                        ),
                      ),
                    TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone')),
                    TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Clinic Email')),
                    TextField(controller: docCtrl, decoration: const InputDecoration(labelText: 'Doctor Name')),
                    TextField(controller: newClinicAdminEmailCtrl, decoration: const InputDecoration(labelText: 'Admin Account Email')),
                    const SizedBox(height: 8),
                    ElevatedButton(
                      onPressed: () async {
                        if (nameCtrl.text.trim().isEmpty) return;
                        final rawAddr = addrCtrl.text.trim();
                        if (rawAddr.isEmpty) {
                          setDialogState(() => addressError = 'Please enter a clinic address.');
                          return;
                        }
                        LatLng? finalLoc = verifiedLocation;
                        String finalAddr = rawAddr;
                        if (finalLoc == null) {
                          setDialogState(() => isSearchingAddress = true);
                          final matches = await GeocodingService.searchAddress(rawAddr);
                          setDialogState(() => isSearchingAddress = false);
                          if (matches.isEmpty) {
                            setDialogState(() => addressError = 'Address not found. Please pick a valid address from suggestions.');
                            return;
                          }
                          finalLoc = matches.first.location;
                          finalAddr = matches.first.displayName;
                        }
                        final id = await FirestoreService.addClinic(
                          Clinic(
                            id: '',
                            name: nameCtrl.text.trim(),
                            specialty: specCtrl.text.trim(),
                            rating: 4.8,
                            reviewCount: 1,
                            hoursStatus: 'Mon–Fri · 08:00–18:00',
                            doctorName: docCtrl.text.trim(),
                            address: finalAddr,
                            phone: phoneCtrl.text.trim(),
                            email: emailCtrl.text.trim(),
                            location: finalLoc,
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
                    const Text('Manage Existing Clinic', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    if (clinics.isEmpty)
                      const Text('No clinics in Firebase yet. Add one above.', style: TextStyle(fontSize: 12, color: Colors.grey))
                    else ...[
                      DropdownButton<String>(
                        value: selectedClinicId,
                        isExpanded: true,
                        items: clinics
                            .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            final c = clinics.firstWhere((item) => item.id == val);
                            setDialogState(() {
                              selectedClinicId = val;
                              ratingCtrl.text = c.rating.toString();
                              reviewsCtrl.text = c.reviewCount.toString();
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: ratingCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(labelText: 'Rating (0.0–5.0)'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: reviewsCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'Reviews Count'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: () async {
                          final parsedRating = double.tryParse(ratingCtrl.text.trim());
                          final parsedReviews = int.tryParse(reviewsCtrl.text.trim());
                          if (selectedClinicId.isEmpty ||
                              parsedRating == null ||
                              parsedRating < 0 ||
                              parsedRating > 5 ||
                              parsedReviews == null ||
                              parsedReviews < 0) {
                            return;
                          }
                          await FirestoreService.updateClinicRatingAndReviews(
                            selectedClinicId,
                            parsedRating,
                            parsedReviews,
                          );
                          clinics = clinics
                              .map((c) => c.id == selectedClinicId
                                  ? c.copyWith(rating: parsedRating, reviewCount: parsedReviews)
                                  : c)
                              .toList();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Updated clinic rating & review count')),
                          );
                        },
                        child: const Text('Update Rating & Reviews'),
                      ),
                      const SizedBox(height: 12),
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
                  ],
                ),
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
      debounce?.cancel();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = currentAccount.palette;
    final bool landscape = isLandscapeLayout(context);

    // ---- Visual layout only: every button below calls the same code as before. ----
    InputDecoration lineField(String label, {Widget? suffix}) => InputDecoration(
          labelText: label,
          labelStyle: themedTextStyle(colour: palette.textSecondary, size: 14.0),
          floatingLabelStyle: themedTextStyle(colour: palette.primary, size: 13.0, weight: 600),
          suffixIcon: suffix,
          contentPadding: const EdgeInsets.symmetric(vertical: 10.0, horizontal: 2.0),
          enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: palette.smoke, width: 1.5)),
          focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: palette.primary, width: 2.0)),
          border: UnderlineInputBorder(borderSide: BorderSide(color: palette.smoke, width: 1.5)),
        );

    final toggles = Wrap(
      spacing: 4,
      runSpacing: 4,
      alignment: WrapAlignment.end,
      children: [
        TextButton.icon(
          onPressed: () {
            setState(() => currentAccount.toggleLanguage());
            notifyAppSettingsChanged();
          },
          icon: Icon(Icons.language, size: 18, color: palette.textSecondary),
          label: BetterText(
            text: currentAccount.language == AppLanguage.english ? 'English' : 'Français',
            size: 13.0,
            colour: palette.textSecondary,
          ),
        ),
        TextButton.icon(
          onPressed: () {
            setState(() => currentAccount.toggleDyslexiaFriendly());
            notifyAppSettingsChanged();
          },
          style: TextButton.styleFrom(
            backgroundColor: currentAccount.dyslexiaFriendly ? palette.secondary : Colors.transparent,
          ),
          icon: Icon(
            Icons.accessibility_new,
            size: 18,
            color: currentAccount.dyslexiaFriendly ? palette.primary : palette.textSecondary,
          ),
          label: BetterText(
            text: currentAccount.t('dyslexia_friendly_short'),
            size: 13.0,
            weight: currentAccount.dyslexiaFriendly ? 600 : 400,
            colour: currentAccount.dyslexiaFriendly ? palette.primary : palette.textSecondary,
          ),
        ),
      ],
    );

    Widget roleButton(String label, bool selected, VoidCallback onTap) => Expanded(
          child: TextButton(
            onPressed: onTap,
            style: TextButton.styleFrom(
              backgroundColor: selected ? palette.primary : Colors.transparent,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(vertical: 12.0),
            ),
            child: BetterText(
              text: label,
              size: 13.0,
              colour: selected ? Colors.white : palette.textPrimary,
              weight: 600,
            ),
          ),
        );

    Widget socialButton({
      required Widget icon,
      required String label,
      required VoidCallback? onPressed,
    }) {
      return Expanded(
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            backgroundColor: palette.smoke.withAlpha(70),
            foregroundColor: palette.textSecondary,
            side: BorderSide(color: palette.smoke),
            padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 12.0),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.0)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              const SizedBox(width: 6),
              Flexible(
                child: BetterText(
                  text: label,
                  size: 13.0,
                  colour: palette.textSecondary,
                  weight: 500,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final formColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BetterText(
          text: _isLogin ? currentAccount.t('login') : currentAccount.t('signup'),
          size: 28.0,
          weight: 700,
          colour: palette.textPrimary,
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(4.0),
          decoration: BoxDecoration(
            color: palette.secondary,
            borderRadius: BorderRadius.circular(999.0),
          ),
          child: Row(
            children: [
              roleButton(currentAccount.t('patient_sign_in'), !_isStaffAdminSignIn,
                  () => setState(() => _isStaffAdminSignIn = false)),
              roleButton(currentAccount.t('staff_admin_sign_in'), _isStaffAdminSignIn,
                  () => setState(() => _isStaffAdminSignIn = true)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (!_isLogin) ...[
          TextField(
            controller: _nameController,
            style: themedTextStyle(colour: palette.textPrimary),
            decoration: lineField(currentAccount.t('name')),
          ),
          const SizedBox(height: 6),
        ],
        TextField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          style: themedTextStyle(colour: palette.textPrimary),
          decoration: lineField(currentAccount.t('email')),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _passwordController,
          obscureText: true,
          style: themedTextStyle(colour: palette.textPrimary),
          decoration: lineField(currentAccount.t('password')),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: _isLoading ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: palette.primary,
            padding: const EdgeInsets.symmetric(vertical: 15.0),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.0)),
          ),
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
                  size: 15.0,
                ),
        ),
        TextButton(
          onPressed: _isLoading
              ? null
              : () {
                  setState(() {
                    _isLogin = !_isLogin;
                    _socialUnavailableMessage = null;
                  });
                },
          child: BetterText(
            text: _isLogin ? currentAccount.t('signup_prompt') : currentAccount.t('login_prompt'),
            colour: palette.primary,
            weight: 700,
            size: 13.5,
            align: TextAlign.center,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(child: Divider(color: palette.smoke)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12.0),
              child: BetterText(text: currentAccount.t('or_continue_with'), size: 12.0, colour: palette.textSecondary),
            ),
            Expanded(child: Divider(color: palette.smoke)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            socialButton(
              icon: Text(
                'G',
                style: themedTextStyle(colour: palette.textSecondary, size: 16.0, weight: 700),
              ),
              label: currentAccount.t('login_with_google'),
              onPressed: _isLoading ? null : _onGoogleButtonPressed,
            ),
            const SizedBox(width: 8),
            socialButton(
              icon: Icon(Icons.window, size: 16, color: palette.textSecondary),
              label: currentAccount.t('login_with_microsoft'),
              onPressed: _isLoading ? null : _showSocialUnavailable,
            ),
            const SizedBox(width: 8),
            socialButton(
              icon: Icon(Icons.apple, size: 18, color: palette.textSecondary),
              label: currentAccount.t('login_with_apple'),
              onPressed: _isLoading ? null : _showSocialUnavailable,
            ),
          ],
        ),
        if (_socialUnavailableMessage != null) ...[
          const SizedBox(height: 10),
          BetterText(
            text: _socialUnavailableMessage!,
            size: 12.5,
            colour: palette.textSecondary,
            align: TextAlign.center,
          ),
        ],
      ],
    );

    final Color panelTop = palette.secondary;
    final Color panelBottom = Color.lerp(palette.secondary, palette.primary, 0.28) ?? palette.secondary;

    final logo = Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(color: palette.background, shape: BoxShape.circle),
      child: Icon(Icons.calendar_month, color: palette.primary, size: 26),
    );

    final illustrationPanel = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [panelTop, panelBottom],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(40, 40, 40, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              logo,
              const SizedBox(width: 12),
              Text('ClinicFlow', style: themedTextStyle(size: 22, weight: 700, colour: palette.primary)),
            ],
          ),
          const SizedBox(height: 24),
          BetterText(
            text: currentAccount.t('login_tagline'),
            size: 26.0,
            weight: 600,
            colour: palette.textPrimary,
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: Image.asset(
                  'assets/images/stethoscope.png',
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (landscape) {
      return Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: palette.isDark ? palette.background : const Color(0xFFEEF3F2),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: (constraints.maxWidth - 40.0).clamp(320.0, 1120.0),
                      child: Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: palette.background,
                          borderRadius: BorderRadius.circular(32.0),
                          boxShadow: [
                            BoxShadow(
                              color: palette.primary.withAlpha(40),
                              blurRadius: 60,
                              offset: const Offset(0, 24),
                            ),
                          ],
                        ),
                        child: IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(flex: 5, child: illustrationPanel),
                              Expanded(
                                flex: 5,
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(48, 20, 48, 24),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      toggles,
                                      const SizedBox(height: 6),
                                      formColumn,
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
    }

    // Phone: soft header with the stethoscope, then the form.
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: palette.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SizedBox(
              width: constraints.maxWidth,
              height: constraints.maxHeight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: constraints.maxWidth,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [panelTop, panelBottom],
                          ),
                          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24.0)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(color: palette.background, shape: BoxShape.circle),
                                    child: Icon(Icons.calendar_month, color: palette.primary, size: 22),
                                  ),
                                  const SizedBox(height: 8),
                                  Text('ClinicFlow', style: themedTextStyle(size: 22, weight: 700, colour: palette.primary)),
                                  const SizedBox(height: 2),
                                  BetterText(
                                    text: currentAccount.t('login_tagline'),
                                    size: 12.5,
                                    colour: palette.textPrimary,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Image.asset(
                              'assets/images/stethoscope.png',
                              height: 96,
                              excludeFromSemantics: true,
                            ),
                          ],
                        ),
                      ),
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 460),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 10, 24, 16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                toggles,
                                const SizedBox(height: 4),
                                formColumn,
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
          },
        ),
      ),
    );
  }
}