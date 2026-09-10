import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'signup_page.dart';
import 'forgot_password_page.dart';
import 'database/database_link.dart';
import 'views/main_homepage.dart';
import 'admin_homepage.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
  });

  @override
  State<LoginPage> createState() =>
      _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey =
  GlobalKey<FormState>();

  final TextEditingController
  emailController =
  TextEditingController();

  final TextEditingController
  passwordController =
  TextEditingController();

  bool obscurePassword = true;
  bool isLoading = false;

  static const Color navy =
  Color(0xFF064A86);

  static const Color lightBlue =
  Color(0xFFF3F8FF);

  static const Color orange =
  Color(0xFFFFB51B);

  static const Color greyText =
  Color(0xFF7A8499);

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();

    super.dispose();
  }

  // =========================================================
  // EMAIL VALIDATION
  // =========================================================

  String? _validateEmail(
      String? value,
      ) {
    final email =
        value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Please enter your email.';
    }

    final emailRegex = RegExp(
      r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$",
    );

    if (!emailRegex.hasMatch(
      email,
    )) {
      return 'Please enter a valid email address.';
    }

    return null;
  }

  // =========================================================
  // PASSWORD VALIDATION
  // =========================================================

  String? _validatePassword(
      String? value,
      ) {
    if ((value ?? '').isEmpty) {
      return 'Please enter your password.';
    }

    return null;
  }

  // =========================================================
  // LOGIN
  // =========================================================

  Future<void> _login() async {
    FocusScope.of(context)
        .unfocus();

    final bool valid =
        _formKey.currentState
            ?.validate() ??
            false;

    if (!valid) {
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final String email =
      emailController.text
          .trim()
          .toLowerCase();

      final String password =
          passwordController.text;

      // =====================================================
      // SUPABASE LOGIN
      // =====================================================

      final AuthResponse response =
      await DatabaseLink
          .client
          .auth
          .signInWithPassword(
        email: email,
        password: password,
      );

      final User? user =
          response.user;

      final Session? session =
          response.session;

      if (user == null ||
          session == null) {
        throw const AuthException(
          'Unable to login. Please try again.',
        );
      }

      debugPrint(
        'LOGIN SUCCESS: ${user.email}',
      );

      // =====================================================
      // CHECK PROFILE EXISTS
      // =====================================================

      final profile =
      await DatabaseLink.client
          .from('profiles')
          .select(
        'id, full_name, email, role, avatar_url, xp',
      ).eq(
        'id',
        user.id,
      ).maybeSingle();

      if (profile == null) {
        await DatabaseLink
            .client
            .auth
            .signOut();

        if (!mounted) {
          return;
        }

        _showErrorMessage(
          'User profile could not be found.',
        );

        return;
      }

      // =====================================================
      // CHECK ROLE
      // =====================================================

      final String role =
      (profile['role']
          ?.toString() ??
          'user')
          .trim()
          .toLowerCase();

      debugPrint(
        'LOGIN ROLE: $role',
      );

      if (role != 'user' &&
          role != 'admin') {
        await DatabaseLink
            .client
            .auth
            .signOut();

        if (!mounted) {
          return;
        }

        _showErrorMessage(
          'Invalid account role.',
        );

        return;
      }

      if (!mounted) {
        return;
      }

      // =====================================================
      // LOGIN SUCCESS -> GO DIRECTLY TO HOME PAGE
      // =====================================================

      if (role == 'admin') {
        Navigator.of(context)
            .pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) =>
            const AdminHomePage(),
          ),
              (route) => false,
        );
      } else {
        Navigator.of(context)
            .pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) =>
            const MalaysiaGoHomePage(),
          ),
              (route) => false,
        );
      }
    }

    // =======================================================
    // SUPABASE AUTH ERROR
    // =======================================================

    on AuthException catch (e) {
      if (!mounted) {
        return;
      }

      String message =
          e.message;

      final String lower =
      message.toLowerCase();

      if (lower.contains(
        'invalid login credentials',
      )) {
        message =
        'Incorrect email or password.';
      } else if (
      lower.contains(
        'too many requests',
      ) ||
          lower.contains(
            'rate limit',
          )) {
        message =
        'Too many attempts. Please try again later.';
      }

      _showErrorMessage(
        message,
      );
    }

    // =======================================================
    // DATABASE ERROR
    // =======================================================

    on PostgrestException catch (e) {
      if (!mounted) {
        return;
      }

      _showErrorMessage(
        'Unable to load user profile: ${e.message}',
      );
    }

    // =======================================================
    // OTHER ERROR
    // =======================================================

    catch (e) {
      debugPrint(
        'LOGIN ERROR: $e',
      );

      if (!mounted) {
        return;
      }

      _showErrorMessage(
        'Something went wrong. Please check your internet connection.',
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // =========================================================
  // OPEN FORGOT PASSWORD
  // =========================================================

  Future<void>
  _openForgotPassword() async {
    FocusScope.of(context)
        .unfocus();

    final String currentEmail =
    emailController.text.trim();

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ForgotPasswordPage(
              initialEmail:
              currentEmail,
            ),
      ),
    );
  }

  // =========================================================
  // ERROR MESSAGE
  // =========================================================

  void _showErrorMessage(
      String message,
      ) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior:
          SnackBarBehavior
              .floating,
          margin:
          const EdgeInsets
              .all(18),
          backgroundColor:
          const Color(
            0xFFD64545,
          ),
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius
                .circular(
              16,
            ),
          ),
          content: Row(
            children: [
              const Icon(
                Icons
                    .error_outline_rounded,
                color:
                Colors.white,
              ),

              const SizedBox(
                width: 10,
              ),

              Expanded(
                child: Text(
                  message,
                  style:
                  const TextStyle(
                    color:
                    Colors.white,
                    fontWeight:
                    FontWeight
                        .w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  // =========================================================
  // INPUT DECORATION
  // =========================================================

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,

      hintStyle:
      const TextStyle(
        color: Color(
          0xFFADB5C4,
        ),
      ),

      prefixIcon: Icon(
        icon,
        color: navy,
      ),

      suffixIcon:
      suffixIcon,

      filled: true,

      fillColor:
      lightBlue,

      contentPadding:
      const EdgeInsets
          .symmetric(
        vertical: 17,
      ),

      errorMaxLines: 2,

      border:
      OutlineInputBorder(
        borderRadius:
        BorderRadius
            .circular(
          18,
        ),
        borderSide:
        BorderSide.none,
      ),

      enabledBorder:
      OutlineInputBorder(
        borderRadius:
        BorderRadius
            .circular(
          18,
        ),
        borderSide:
        const BorderSide(
          color: Color(
            0xFFE5EEFA,
          ),
        ),
      ),

      focusedBorder:
      OutlineInputBorder(
        borderRadius:
        BorderRadius
            .circular(
          18,
        ),
        borderSide:
        const BorderSide(
          color: navy,
          width: 1.4,
        ),
      ),

      errorBorder:
      OutlineInputBorder(
        borderRadius:
        BorderRadius
            .circular(
          18,
        ),
        borderSide:
        const BorderSide(
          color:
          Colors.redAccent,
        ),
      ),

      focusedErrorBorder:
      OutlineInputBorder(
        borderRadius:
        BorderRadius
            .circular(
          18,
        ),
        borderSide:
        const BorderSide(
          color:
          Colors.redAccent,
          width: 1.4,
        ),
      ),
    );
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(
      BuildContext context,
      ) {
    return Scaffold(
      backgroundColor:
      Colors.white,
      body: SafeArea(
        child:
        SingleChildScrollView(
          padding:
          const EdgeInsets
              .symmetric(
            horizontal: 26,
          ),
          child: Form(
            key: _formKey,
            autovalidateMode:
            AutovalidateMode
                .onUserInteraction,
            child: Column(
              children: [
                const SizedBox(
                  height: 14,
                ),

                // ===========================================
                // BACK BUTTON
                // ===========================================

                Align(
                  alignment:
                  Alignment
                      .centerLeft,
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration:
                    BoxDecoration(
                      color:
                      Colors.white,
                      shape:
                      BoxShape
                          .circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors
                              .black
                              .withValues(
                            alpha:
                            0.08,
                          ),
                          blurRadius:
                          12,
                          offset:
                          const Offset(
                            0,
                            4,
                          ),
                        ),
                      ],
                    ),
                    child:
                    IconButton(
                      onPressed:
                      isLoading
                          ? null
                          : () {
                        Navigator.pop(
                          context,
                        );
                      },
                      icon:
                      const Icon(
                        Icons
                            .arrow_back,
                        color: navy,
                      ),
                    ),
                  ),
                ),

                const SizedBox(
                  height: 8,
                ),

                // ===========================================
                // LOGO
                // ===========================================

                Image.asset(
                  'assets/images/malaysia_go_logo.png',
                  width: 170,
                  fit:
                  BoxFit.contain,
                ),

                const SizedBox(
                  height: 12,
                ),

                const Text(
                  'Welcome Back!',
                  style:
                  TextStyle(
                    color: navy,
                    fontSize: 30,
                    fontWeight:
                    FontWeight
                        .w800,
                  ),
                ),

                const SizedBox(
                  height: 6,
                ),

                const Text(
                  'Login and continue your Malaysia adventure ✨',
                  textAlign:
                  TextAlign
                      .center,
                  style:
                  TextStyle(
                    color:
                    greyText,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),

                const SizedBox(
                  height: 30,
                ),

                // ===========================================
                // EMAIL
                // ===========================================

                const _InputLabel(
                  icon:
                  Icons
                      .email_outlined,
                  title:
                  'Email',
                ),

                const SizedBox(
                  height: 8,
                ),

                TextFormField(
                  controller:
                  emailController,
                  keyboardType:
                  TextInputType
                      .emailAddress,
                  textInputAction:
                  TextInputAction
                      .next,
                  autocorrect:
                  false,
                  enableSuggestions:
                  false,
                  validator:
                  _validateEmail,
                  decoration:
                  _inputDecoration(
                    hint:
                    'Enter your email',
                    icon:
                    Icons
                        .email_outlined,
                  ),
                ),

                const SizedBox(
                  height: 20,
                ),

                // ===========================================
                // PASSWORD
                // ===========================================

                const _InputLabel(
                  icon:
                  Icons
                      .lock_outline,
                  title:
                  'Password',
                ),

                const SizedBox(
                  height: 8,
                ),

                TextFormField(
                  controller:
                  passwordController,
                  obscureText:
                  obscurePassword,
                  textInputAction:
                  TextInputAction
                      .done,
                  validator:
                  _validatePassword,
                  onFieldSubmitted:
                      (_) {
                    if (!isLoading) {
                      _login();
                    }
                  },
                  decoration:
                  _inputDecoration(
                    hint:
                    'Enter your password',
                    icon:
                    Icons
                        .lock_outline,
                    suffixIcon:
                    IconButton(
                      onPressed:
                          () {
                        setState(
                              () {
                            obscurePassword =
                            !obscurePassword;
                          },
                        );
                      },
                      icon: Icon(
                        obscurePassword
                            ? Icons
                            .visibility_off_outlined
                            : Icons
                            .visibility_outlined,
                        color:
                        greyText,
                      ),
                    ),
                  ),
                ),

                const SizedBox(
                  height: 8,
                ),

                // ===========================================
                // FORGOT PASSWORD
                // ===========================================

                Align(
                  alignment:
                  Alignment
                      .centerRight,
                  child:
                  TextButton(
                    onPressed:
                    isLoading
                        ? null
                        : _openForgotPassword,
                    child:
                    const Text(
                      'Forgot Password?',
                      style:
                      TextStyle(
                        color: navy,
                        fontWeight:
                        FontWeight
                            .w700,
                      ),
                    ),
                  ),
                ),

                const SizedBox(
                  height: 12,
                ),

                // ===========================================
                // LOGIN BUTTON
                // ===========================================

                SizedBox(
                  width:
                  double.infinity,
                  height: 54,
                  child:
                  ElevatedButton(
                    onPressed:
                    isLoading
                        ? null
                        : _login,
                    style:
                    ElevatedButton
                        .styleFrom(
                      backgroundColor:
                      navy,
                      foregroundColor:
                      Colors.white,
                      disabledBackgroundColor:
                      navy
                          .withValues(
                        alpha:
                        0.55,
                      ),
                      elevation: 5,
                      shadowColor:
                      const Color(
                        0x55064A86,
                      ),
                      shape:
                      RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius
                            .circular(
                          28,
                        ),
                      ),
                    ),
                    child:
                    isLoading
                        ? const SizedBox(
                      width:
                      23,
                      height:
                      23,
                      child:
                      CircularProgressIndicator(
                        strokeWidth:
                        2.5,
                        color:
                        Colors.white,
                      ),
                    )
                        : const Text(
                      'Login',
                      style:
                      TextStyle(
                        fontSize:
                        17,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),
                  ),
                ),

                const SizedBox(
                  height: 22,
                ),

                // ===========================================
                // OR
                // ===========================================

                const Row(
                  children: [
                    Expanded(
                      child:
                      Divider(
                        color:
                        Color(
                          0xFFE5E7EB,
                        ),
                      ),
                    ),

                    Padding(
                      padding:
                      EdgeInsets
                          .symmetric(
                        horizontal:
                        12,
                      ),
                      child:
                      Text(
                        'or',
                        style:
                        TextStyle(
                          color:
                          greyText,
                        ),
                      ),
                    ),

                    Expanded(
                      child:
                      Divider(
                        color:
                        Color(
                          0xFFE5E7EB,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(
                  height: 18,
                ),

                // ===========================================
                // SIGN UP
                // ===========================================

                Container(
                  width:
                  double.infinity,
                  padding:
                  const EdgeInsets
                      .symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                  decoration:
                  BoxDecoration(
                    color:
                    const Color(
                      0xFFFFFAED,
                    ),
                    borderRadius:
                    BorderRadius
                        .circular(
                      18,
                    ),
                    border:
                    Border.all(
                      color:
                      const Color(
                        0xFFFFE5A3,
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment:
                    MainAxisAlignment
                        .center,
                    children: [
                      const Text(
                        'New to Malaysia GO?',
                        style:
                        TextStyle(
                          color:
                          greyText,
                          fontSize:
                          14,
                        ),
                      ),

                      TextButton(
                        onPressed:
                        isLoading
                            ? null
                            : () {
                          Navigator
                              .push(
                            context,
                            MaterialPageRoute(
                              builder:
                                  (_) =>
                              const SignUpPage(),
                            ),
                          );
                        },
                        child:
                        const Text(
                          'Sign Up',
                          style:
                          TextStyle(
                            color:
                            navy,
                            fontWeight:
                            FontWeight
                                .w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(
                  height: 24,
                ),

                // ===========================================
                // FOOTER
                // ===========================================

                const Row(
                  mainAxisAlignment:
                  MainAxisAlignment
                      .center,
                  children: [
                    Icon(
                      Icons
                          .location_on_rounded,
                      color:
                      orange,
                      size: 18,
                    ),

                    SizedBox(
                      width: 6,
                    ),

                    Text(
                      'Your next Malaysian adventure awaits!',
                      style:
                      TextStyle(
                        color:
                        greyText,
                        fontSize:
                        12,
                      ),
                    ),
                  ],
                ),

                const SizedBox(
                  height: 24,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ===========================================================
// INPUT LABEL
// ===========================================================

class _InputLabel
    extends StatelessWidget {
  final IconData icon;
  final String title;

  const _InputLabel({
    required this.icon,
    required this.title,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    return Row(
      children: [
        Icon(
          icon,
          size: 19,
          color:
          const Color(
            0xFF064A86,
          ),
        ),

        const SizedBox(
          width: 7,
        ),

        Text(
          title,
          style:
          const TextStyle(
            color: Color(
              0xFF102A56,
            ),
            fontSize: 15,
            fontWeight:
            FontWeight
                .w700,
          ),
        ),
      ],
    );
  }
}