import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database/database_link.dart';
import 'login_page.dart';

class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({
    super.key,
  });

  @override
  State<ResetPasswordPage> createState() =>
      _ResetPasswordPageState();
}

class _ResetPasswordPageState
    extends State<ResetPasswordPage> {
  final _formKey =
  GlobalKey<FormState>();

  final TextEditingController
  passwordController =
  TextEditingController();

  final TextEditingController
  confirmPasswordController =
  TextEditingController();

  bool obscurePassword = true;
  bool obscureConfirmPassword = true;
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
    passwordController.dispose();
    confirmPasswordController.dispose();

    super.dispose();
  }

  // =========================================================
  // PASSWORD VALIDATION
  // =========================================================

  String? _validatePassword(
      String? value,
      ) {
    final String password =
        value ?? '';

    if (password.isEmpty) {
      return 'Please enter a new password.';
    }

    if (password.length < 8) {
      return 'Password must be at least 8 characters.';
    }

    if (!RegExp(r'[A-Z]')
        .hasMatch(password)) {
      return 'Include at least one uppercase letter.';
    }

    if (!RegExp(r'[a-z]')
        .hasMatch(password)) {
      return 'Include at least one lowercase letter.';
    }

    if (!RegExp(r'[0-9]')
        .hasMatch(password)) {
      return 'Include at least one number.';
    }

    if (!RegExp(
      r'''[!@#$%^&*(),.?":{}|<>_\-+=/\\]''',
    ).hasMatch(password)) {
      return 'Include at least one special character.';
    }

    return null;
  }

  // =========================================================
  // CONFIRM PASSWORD VALIDATION
  // =========================================================

  String? _validateConfirmPassword(
      String? value,
      ) {
    final String confirmPassword =
        value ?? '';

    if (confirmPassword.isEmpty) {
      return 'Please confirm your new password.';
    }

    if (confirmPassword !=
        passwordController.text) {
      return 'Passwords do not match.';
    }

    return null;
  }

  // =========================================================
  // UPDATE PASSWORD
  // =========================================================

  Future<void> _updatePassword() async {
    FocusScope.of(context).unfocus();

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
      final String newPassword =
          passwordController.text;

      // =====================================================
      // CHECK RECOVERY SESSION
      // =====================================================

      final Session? session =
          DatabaseLink
              .client
              .auth
              .currentSession;

      if (session == null) {
        throw const AuthException(
          'Your password reset link has expired or is invalid. Please request a new reset link.',
        );
      }

      // =====================================================
      // UPDATE PASSWORD
      // =====================================================
      //
      // Supabase automatically prevents:
      //
      // New Password == Current Password
      //
      // If same:
      // Auth error = same_password
      //

      await DatabaseLink.client.auth
          .updateUser(
        UserAttributes(
          password: newPassword,
        ),
      );

      if (!mounted) {
        return;
      }

      await _showSuccessDialog();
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

      final String lowerMessage =
      e.message
          .toLowerCase();

      // =====================================================
      // SAME PASSWORD
      // =====================================================

      if (
      lowerMessage.contains(
        'same_password',
      ) ||
          lowerMessage.contains(
            'same password',
          ) ||
          lowerMessage.contains(
            'different password',
          ) ||
          lowerMessage.contains(
            'new password should be different',
          )) {
        message =
        'New password cannot be the same as your current password. Please choose a different password.';
      }

      // =====================================================
      // WEAK PASSWORD
      // =====================================================

      else if (
      lowerMessage.contains(
        'weak password',
      ) ||
          lowerMessage.contains(
            'password is too weak',
          )) {
        message =
        'Your new password is too weak. Please choose a stronger password.';
      }

      // =====================================================
      // EXPIRED / INVALID SESSION
      // =====================================================

      else if (
      lowerMessage.contains(
        'expired',
      ) ||
          lowerMessage.contains(
            'invalid session',
          ) ||
          lowerMessage.contains(
            'session not found',
          )) {
        message =
        'Your password reset link has expired or is invalid. Please request a new reset link.';
      }

      _showErrorMessage(
        message,
      );
    }

    // =======================================================
    // OTHER ERROR
    // =======================================================

    catch (e) {
      debugPrint(
        'RESET PASSWORD ERROR: $e',
      );

      if (!mounted) {
        return;
      }

      _showErrorMessage(
        'Unable to update your password. Please try again.',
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
  // SUCCESS DIALOG
  // =========================================================

  Future<void>
  _showSuccessDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (
          BuildContext dialogContext,
          ) {
        return Dialog(
          backgroundColor:
          Colors.transparent,
          insetPadding:
          const EdgeInsets
              .symmetric(
            horizontal: 28,
          ),
          child: Container(
            padding:
            const EdgeInsets
                .fromLTRB(
              24,
              28,
              24,
              22,
            ),
            decoration:
            BoxDecoration(
              color:
              Colors.white,
              borderRadius:
              BorderRadius
                  .circular(
                30,
              ),
              boxShadow:
              const [
                BoxShadow(
                  color:
                  Color(
                    0x25000000,
                  ),
                  blurRadius:
                  30,
                  offset:
                  Offset(
                    0,
                    12,
                  ),
                ),
              ],
            ),
            child: Column(
              mainAxisSize:
              MainAxisSize.min,
              children: [
                // ===========================================
                // SUCCESS ICON
                // ===========================================

                Container(
                  width: 92,
                  height: 92,
                  decoration:
                  const BoxDecoration(
                    shape:
                    BoxShape.circle,
                    color:
                    Color(
                      0xFFEAF6FF,
                    ),
                  ),
                  child:
                  const Icon(
                    Icons
                        .check_circle_rounded,
                    color:
                    Color(
                      0xFF2E7CF6,
                    ),
                    size:
                    68,
                  ),
                ),

                const SizedBox(
                  height: 20,
                ),

                // ===========================================
                // TITLE
                // ===========================================

                const Text(
                  'Password Updated!',
                  textAlign:
                  TextAlign.center,
                  style:
                  TextStyle(
                    color:
                    navy,
                    fontSize:
                    24,
                    fontWeight:
                    FontWeight
                        .w800,
                  ),
                ),

                const SizedBox(
                  height: 9,
                ),

                const Text(
                  'Your password has been changed successfully. You can now log in using your new password.',
                  textAlign:
                  TextAlign.center,
                  style:
                  TextStyle(
                    color:
                    greyText,
                    fontSize:
                    13,
                    height:
                    1.5,
                  ),
                ),

                const SizedBox(
                  height: 24,
                ),

                // ===========================================
                // BACK TO LOGIN
                // ===========================================

                SizedBox(
                  width:
                  double.infinity,
                  height:
                  51,
                  child:
                  ElevatedButton(
                    onPressed:
                        () async {
                      // Recovery session 已经完成。
                      // 清除 session，
                      // 要求用户用新 password 登录。

                      await DatabaseLink
                          .client
                          .auth
                          .signOut();

                      if (!mounted) {
                        return;
                      }

                      // Close dialog
                      Navigator.of(
                        dialogContext,
                      ).pop();

                      if (!mounted) {
                        return;
                      }

                      // Back to Login Page
                      Navigator.of(
                        context,
                      ).pushAndRemoveUntil(
                        MaterialPageRoute(
                          builder:
                              (_) =>
                          const LoginPage(),
                        ),
                            (route) =>
                        false,
                      );
                    },
                    style:
                    ElevatedButton
                        .styleFrom(
                      backgroundColor:
                      navy,
                      foregroundColor:
                      Colors.white,
                      elevation:
                      4,
                      shadowColor:
                      const Color(
                        0x55064A86,
                      ),
                      shape:
                      RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius
                            .circular(
                          26,
                        ),
                      ),
                    ),
                    child:
                    const Text(
                      'Back to Login',
                      style:
                      TextStyle(
                        fontSize:
                        15,
                        fontWeight:
                        FontWeight
                            .w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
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
              .all(
            18,
          ),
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
          content:
          Row(
            children: [
              const Icon(
                Icons
                    .error_outline_rounded,
                color:
                Colors.white,
              ),

              const SizedBox(
                width:
                10,
              ),

              Expanded(
                child:
                Text(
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
      hintText:
      hint,

      hintStyle:
      const TextStyle(
        color:
        Color(
          0xFFADB5C4,
        ),
      ),

      prefixIcon:
      Icon(
        icon,
        color:
        navy,
      ),

      suffixIcon:
      suffixIcon,

      filled:
      true,

      fillColor:
      lightBlue,

      contentPadding:
      const EdgeInsets
          .symmetric(
        vertical:
        17,
      ),

      errorMaxLines:
      2,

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
          color:
          Color(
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
          color:
          navy,
          width:
          1.4,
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
          Colors
              .redAccent,
          width:
          1.2,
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
          Colors
              .redAccent,
          width:
          1.4,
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
      body:
      SafeArea(
        child:
        SingleChildScrollView(
          padding:
          const EdgeInsets
              .symmetric(
            horizontal:
            26,
          ),
          child:
          Form(
            key:
            _formKey,
            autovalidateMode:
            AutovalidateMode
                .onUserInteraction,
            child:
            Column(
              children: [
                const SizedBox(
                  height:
                  42,
                ),

                // ===========================================
                // ICON
                // ===========================================

                Container(
                  width:
                  92,
                  height:
                  92,
                  decoration:
                  const BoxDecoration(
                    shape:
                    BoxShape
                        .circle,
                    color:
                    Color(
                      0xFFEAF4FF,
                    ),
                  ),
                  child:
                  const Icon(
                    Icons
                        .password_rounded,
                    color:
                    navy,
                    size:
                    46,
                  ),
                ),

                const SizedBox(
                  height:
                  22,
                ),

                // ===========================================
                // TITLE
                // ===========================================

                const Text(
                  'Create New Password',
                  textAlign:
                  TextAlign
                      .center,
                  style:
                  TextStyle(
                    color:
                    navy,
                    fontSize:
                    27,
                    fontWeight:
                    FontWeight
                        .w800,
                  ),
                ),

                const SizedBox(
                  height:
                  8,
                ),

                const Text(
                  'Choose a strong password that is different from your current password.',
                  textAlign:
                  TextAlign
                      .center,
                  style:
                  TextStyle(
                    color:
                    greyText,
                    fontSize:
                    14,
                    height:
                    1.5,
                  ),
                ),

                const SizedBox(
                  height:
                  30,
                ),

                // ===========================================
                // NEW PASSWORD
                // ===========================================

                const Align(
                  alignment:
                  Alignment
                      .centerLeft,
                  child:
                  Text(
                    'New Password',
                    style:
                    TextStyle(
                      color:
                      Color(
                        0xFF102A56,
                      ),
                      fontSize:
                      15,
                      fontWeight:
                      FontWeight
                          .w700,
                    ),
                  ),
                ),

                const SizedBox(
                  height:
                  8,
                ),

                TextFormField(
                  controller:
                  passwordController,
                  obscureText:
                  obscurePassword,
                  validator:
                  _validatePassword,
                  textInputAction:
                  TextInputAction
                      .next,
                  onChanged:
                      (_) {
                    if (confirmPasswordController
                        .text
                        .isNotEmpty) {
                      _formKey
                          .currentState
                          ?.validate();
                    }
                  },
                  decoration:
                  _inputDecoration(
                    hint:
                    'Enter new password',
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
                      icon:
                      Icon(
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
                  height:
                  8,
                ),

                const Align(
                  alignment:
                  Alignment
                      .centerLeft,
                  child:
                  Text(
                    'Use 8+ characters with uppercase, lowercase, number and special character. Do not reuse your current password.',
                    style:
                    TextStyle(
                      color:
                      Color(
                        0xFF8E99AE,
                      ),
                      fontSize:
                      11,
                      height:
                      1.3,
                    ),
                  ),
                ),

                const SizedBox(
                  height:
                  20,
                ),

                // ===========================================
                // CONFIRM PASSWORD
                // ===========================================

                const Align(
                  alignment:
                  Alignment
                      .centerLeft,
                  child:
                  Text(
                    'Confirm New Password',
                    style:
                    TextStyle(
                      color:
                      Color(
                        0xFF102A56,
                      ),
                      fontSize:
                      15,
                      fontWeight:
                      FontWeight
                          .w700,
                    ),
                  ),
                ),

                const SizedBox(
                  height:
                  8,
                ),

                TextFormField(
                  controller:
                  confirmPasswordController,
                  obscureText:
                  obscureConfirmPassword,
                  validator:
                  _validateConfirmPassword,
                  textInputAction:
                  TextInputAction
                      .done,
                  onFieldSubmitted:
                      (_) {
                    if (!isLoading) {
                      _updatePassword();
                    }
                  },
                  decoration:
                  _inputDecoration(
                    hint:
                    'Re-enter new password',
                    icon:
                    Icons
                        .lock_reset_outlined,
                    suffixIcon:
                    IconButton(
                      onPressed:
                          () {
                        setState(
                              () {
                            obscureConfirmPassword =
                            !obscureConfirmPassword;
                          },
                        );
                      },
                      icon:
                      Icon(
                        obscureConfirmPassword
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
                  height:
                  28,
                ),

                // ===========================================
                // UPDATE PASSWORD
                // ===========================================

                SizedBox(
                  width:
                  double.infinity,
                  height:
                  54,
                  child:
                  ElevatedButton(
                    onPressed:
                    isLoading
                        ? null
                        : _updatePassword,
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
                      elevation:
                      5,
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
                      'Update Password',
                      style:
                      TextStyle(
                        fontSize:
                        16,
                        fontWeight:
                        FontWeight
                            .w800,
                      ),
                    ),
                  ),
                ),

                const SizedBox(
                  height:
                  24,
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
                          .security_rounded,
                      color:
                      orange,
                      size:
                      17,
                    ),

                    SizedBox(
                      width:
                      6,
                    ),

                    Text(
                      'Secure password recovery',
                      style:
                      TextStyle(
                        color:
                        greyText,
                        fontSize:
                        11,
                      ),
                    ),
                  ],
                ),

                const SizedBox(
                  height:
                  24,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}