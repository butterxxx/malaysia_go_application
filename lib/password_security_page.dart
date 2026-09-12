import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database/database_link.dart';

class PasswordSecurityPage extends StatefulWidget {
  const PasswordSecurityPage({
    super.key,
  });

  @override
  State<PasswordSecurityPage> createState() =>
      _PasswordSecurityPageState();
}

class _PasswordSecurityPageState
    extends State<PasswordSecurityPage> {
  static const Color deepBlue =
  Color(0xFF064A86);

  static const Color navy =
  Color(0xFF102257);

  static const Color primaryBlue =
  Color(0xFF2E7CF6);

  static const Color yellow =
  Color(0xFFFFB51B);

  static const Color softBlue =
  Color(0xFFF3F8FF);

  static const Color greyText =
  Color(0xFF7A8499);

  final TextEditingController
  _currentPasswordController =
  TextEditingController();

  final TextEditingController
  _newPasswordController =
  TextEditingController();

  final TextEditingController
  _confirmPasswordController =
  TextEditingController();

  bool _isChanging = false;

  bool _showCurrentPassword = false;
  bool _showNewPassword = false;
  bool _showConfirmPassword = false;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // =========================================================
  // CHANGE PASSWORD
  // =========================================================

  Future<void> _changePassword() async {
    final String currentPassword =
        _currentPasswordController.text;

    final String newPassword =
        _newPasswordController.text;

    final String confirmPassword =
        _confirmPasswordController.text;

    // =========================================================
    // BASIC VALIDATION
    // =========================================================

    if (currentPassword.isEmpty) {
      _showMessage(
        'Please enter your current password.',
        isError: true,
      );
      return;
    }

    if (newPassword.isEmpty) {
      _showMessage(
        'Please enter your new password.',
        isError: true,
      );
      return;
    }

    // Minimum 12 characters
    if (newPassword.length < 8) {
      _showMessage(
        'Your password must contain at least 12 characters.',
        isError: true,
      );
      return;
    }

    // Uppercase
    if (!RegExp(r'[A-Z]').hasMatch(newPassword)) {
      _showMessage(
        'Your password must contain at least one uppercase letter.',
        isError: true,
      );
      return;
    }

    // Lowercase
    if (!RegExp(r'[a-z]').hasMatch(newPassword)) {
      _showMessage(
        'Your password must contain at least one lowercase letter.',
        isError: true,
      );
      return;
    }

    // Number
    if (!RegExp(r'[0-9]').hasMatch(newPassword)) {
      _showMessage(
        'Your password must contain at least one number.',
        isError: true,
      );
      return;
    }

    // Special character
    if (!RegExp(r'[!@#$%^&*(),.?":{}|<>_\-\\/\[\]+=;''`~]')
        .hasMatch(newPassword)) {
      _showMessage(
        'Your password must contain at least one special character.',
        isError: true,
      );
      return;
    }

    if (confirmPassword.isEmpty) {
      _showMessage(
        'Please confirm your new password.',
        isError: true,
      );
      return;
    }

    if (newPassword != confirmPassword) {
      _showMessage(
        'The passwords do not match.',
        isError: true,
      );
      return;
    }

    if (currentPassword == newPassword) {
      _showMessage(
        'Your new password must be different from your current password.',
        isError: true,
      );
      return;
    }

    // =========================================================
    // USER
    // =========================================================

    final User? user =
        DatabaseLink.client.auth.currentUser;

    if (user == null ||
        user.email == null) {
      _showMessage(
        'Your session has expired. Please login again.',
        isError: true,
      );
      return;
    }

    // =========================================================
    // EMAIL CHECK
    // =========================================================

    final String email =
    user.email!.trim().toLowerCase();

    final String passwordLower =
    newPassword.toLowerCase();

    if (email.isNotEmpty &&
        passwordLower.contains(email)) {
      _showMessage(
        'Your password should not contain your email address.',
        isError: true,
      );
      return;
    }

    if (!mounted) return;

    setState(() {
      _isChanging = true;
    });

    try {
      // =======================================================
      // 1. VERIFY CURRENT PASSWORD
      // =======================================================

      await DatabaseLink.client.auth
          .signInWithPassword(
        email: user.email!,
        password: currentPassword,
      );

      // =======================================================
      // 2. CHECK PASSWORD HISTORY
      // =======================================================

      final bool passwordWasUsed =
      await DatabaseLink.client
          .rpc(
        'check_password_reuse',
        params: {
          'new_password': newPassword,
        },
      );

      if (passwordWasUsed) {
        if (!mounted) return;

        setState(() {
          _isChanging = false;
        });

        _showMessage(
          'You cannot reuse a previous password. Please choose a different password.',
          isError: true,
        );

        return;
      }

      // =======================================================
      // 3. SAVE CURRENT PASSWORD HASH
      // =======================================================

      await DatabaseLink.client.rpc(
        'save_current_password_to_history',
      );

      // =======================================================
      // 4. UPDATE PASSWORD
      // =======================================================

      await DatabaseLink.client.auth.updateUser(
        UserAttributes(
          password: newPassword,
        ),
      );

      if (!mounted) return;

      setState(() {
        _isChanging = false;
      });

      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();

      // =======================================================
      // SUCCESS
      // =======================================================

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius:
              BorderRadius.circular(24),
            ),
            title: const Row(
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xFF18A66A),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Password Updated',
                    style: TextStyle(
                      color: navy,
                      fontWeight:
                      FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            content: const Text(
              'Your password has been changed successfully. Please login again using your new password.',
              style: TextStyle(
                color: greyText,
                height: 1.4,
              ),
            ),
            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(
                    dialogContext,
                  );
                },
                style:
                ElevatedButton.styleFrom(
                  backgroundColor:
                  deepBlue,
                  foregroundColor:
                  Colors.white,
                  shape:
                  RoundedRectangleBorder(
                    borderRadius:
                    BorderRadius.circular(20),
                  ),
                ),
                child: const Text(
                  'Continue',
                ),
              ),
            ],
          );
        },
      );

      // =======================================================
      // LOGOUT AFTER PASSWORD CHANGE
      // =======================================================

      await DatabaseLink.client.auth.signOut();

      if (!mounted) return;

      Navigator.of(context).popUntil(
            (route) => route.isFirst,
      );
    } on AuthException catch (e) {
      debugPrint(
        'Password change AuthException: ${e.message}',
      );

      if (!mounted) return;

      setState(() {
        _isChanging = false;
      });

      String message =
          e.message;

      if (message
          .toLowerCase()
          .contains('invalid login')) {
        message =
        'Your current password is incorrect.';
      }

      _showMessage(
        message,
        isError: true,
      );
    } catch (e) {
      debugPrint(
        'Password change error: $e',
      );

      if (!mounted) return;

      setState(() {
        _isChanging = false;
      });

      _showMessage(
        'Unable to change your password. Please try again.',
        isError: true,
      );
    }
  }
  // =========================================================
  // PASSWORD FIELD
  // =========================================================

  Widget _buildPasswordField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required bool obscureText,
    required VoidCallback onToggle,
  }) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: greyText,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          obscureText: obscureText,
          enabled: !_isChanging,
          style: const TextStyle(
            color: navy,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              color: Color(0xFFA7B0BE),
              fontSize: 13,
            ),
            prefixIcon: const Icon(
              Icons.lock_outline_rounded,
              color: deepBlue,
              size: 21,
            ),
            suffixIcon: IconButton(
              onPressed: onToggle,
              icon: Icon(
                obscureText
                    ? Icons
                    .visibility_off_outlined
                    : Icons
                    .visibility_outlined,
                color: greyText,
                size: 21,
              ),
            ),
            filled: true,
            fillColor: softBlue,
            contentPadding:
            const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
            border: OutlineInputBorder(
              borderRadius:
              BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            enabledBorder:
            OutlineInputBorder(
              borderRadius:
              BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            focusedBorder:
            OutlineInputBorder(
              borderRadius:
              BorderRadius.circular(14),
              borderSide:
              const BorderSide(
                color: primaryBlue,
                width: 1.2,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // =========================================================
  // MESSAGE
  // =========================================================

  void _showMessage(
      String message, {
        bool isError = false,
      }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior:
          SnackBarBehavior.floating,
          margin:
          const EdgeInsets.all(18),
          backgroundColor:
          isError
              ? const Color(0xFFD64545)
              : deepBlue,
          content: Text(message),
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
      const Color(0xFFF7F9FC),
      body: SafeArea(
        child: SingleChildScrollView(
          padding:
          const EdgeInsets.fromLTRB(
            20,
            14,
            20,
            32,
          ),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              // TOP BAR
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration:
                    BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black
                              .withValues(
                            alpha: 0.07,
                          ),
                          blurRadius: 10,
                          offset:
                          const Offset(
                            0,
                            4,
                          ),
                        ),
                      ],
                    ),
                    child: IconButton(
                      onPressed: () {
                        Navigator.pop(
                          context,
                        );
                      },
                      icon: const Icon(
                        Icons
                            .arrow_back_rounded,
                        color: deepBlue,
                      ),
                    ),
                  ),
                  const Expanded(
                    child: Text(
                      'Password & Security',
                      textAlign:
                      TextAlign.center,
                      style: TextStyle(
                        color: navy,
                        fontSize: 20,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(
                    width: 46,
                  ),
                ],
              ),

              const SizedBox(height: 28),

              // SECURITY HEADER
              Container(
                width: double.infinity,
                padding:
                const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient:
                  const LinearGradient(
                    begin:
                    Alignment.topLeft,
                    end:
                    Alignment.bottomRight,
                    colors: [
                      Color(0xFF064A86),
                      Color(0xFF2E7CF6),
                    ],
                  ),
                  borderRadius:
                  BorderRadius.circular(
                    22,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration:
                      BoxDecoration(
                        color: Colors.white
                            .withValues(
                          alpha: 0.15,
                        ),
                        borderRadius:
                        BorderRadius.circular(
                          16,
                        ),
                      ),
                      child: const Icon(
                        Icons
                            .security_rounded,
                        color: yellow,
                        size: 29,
                      ),
                    ),
                    const SizedBox(
                      width: 15,
                    ),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment
                            .start,
                        children: [
                          Text(
                            'Keep your account secure',
                            style: TextStyle(
                              color:
                              Colors.white,
                              fontSize: 16,
                              fontWeight:
                              FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Update your password regularly to protect your Malaysia GO account.',
                            style: TextStyle(
                              color:
                              Color(0xFFDCEBFF),
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              const Text(
                'Change Password',
                style: TextStyle(
                  color: navy,
                  fontSize: 18,
                  fontWeight:
                  FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),

              const SizedBox(height: 14),

              Container(
                width: double.infinity,
                padding:
                const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                  BorderRadius.circular(
                    20,
                  ),
                  border: Border.all(
                    color: const Color(
                      0xFFE5EAF1,
                    ),
                  ),
                ),
                child: Column(
                  children: [
                    _buildPasswordField(
                      label:
                      'Current Password',
                      hint:
                      'Enter your current password',
                      controller:
                      _currentPasswordController,
                      obscureText:
                      !_showCurrentPassword,
                      onToggle: () {
                        setState(() {
                          _showCurrentPassword =
                          !_showCurrentPassword;
                        });
                      },
                    ),

                    const SizedBox(
                      height: 18,
                    ),

                    _buildPasswordField(
                      label:
                      'New Password',
                      hint:
                      'Enter your new password',
                      controller:
                      _newPasswordController,
                      obscureText:
                      !_showNewPassword,
                      onToggle: () {
                        setState(() {
                          _showNewPassword =
                          !_showNewPassword;
                        });
                      },
                    ),

                    const SizedBox(
                      height: 18,
                    ),

                    _buildPasswordField(
                      label:
                      'Confirm New Password',
                      hint:
                      'Re-enter your new password',
                      controller:
                      _confirmPasswordController,
                      obscureText:
                      !_showConfirmPassword,
                      onToggle: () {
                        setState(() {
                          _showConfirmPassword =
                          !_showConfirmPassword;
                        });
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // PASSWORD REQUIREMENTS
              Container(
                width: double.infinity,
                padding:
                const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: softBlue,
                  borderRadius:
                  BorderRadius.circular(
                    18,
                  ),
                  border: Border.all(
                    color: const Color(
                      0xFFDCEBFA,
                    ),
                  ),
                ),
                child: const Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Password requirements',
                      style: TextStyle(
                        color: navy,
                        fontSize: 13,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 10),
                    const _Requirement(
                      text: 'At least 8 characters',
                    ),
                    _Requirement(
                      text: 'At least one uppercase letter (A-Z)',
                    ),
                    _Requirement(
                      text: 'At least one lowercase letter (a-z)',
                    ),
                    _Requirement(
                      text: 'At least one number (0-9)',
                    ),
                    _Requirement(
                      text: 'At least one special character',
                    ),
                    _Requirement(
                      text: 'Cannot contain your email address',
                    ),
                    _Requirement(
                      text: 'Cannot reuse a previously used password',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed:
                  _isChanging
                      ? null
                      : _changePassword,
                  style: ElevatedButton
                      .styleFrom(
                    backgroundColor:
                    deepBlue,
                    foregroundColor:
                    Colors.white,
                    disabledBackgroundColor:
                    deepBlue.withValues(
                      alpha: 0.55,
                    ),
                    elevation: 0,
                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.circular(
                        27,
                      ),
                    ),
                  ),
                  child: _isChanging
                      ? const SizedBox(
                    width: 21,
                    height: 21,
                    child:
                    CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color:
                      Colors.white,
                    ),
                  )
                      : const Text(
                    'Update Password',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight:
                      FontWeight.w800,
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

// ===========================================================
// REQUIREMENT
// ===========================================================

class _Requirement extends StatelessWidget {
  final String text;

  const _Requirement({
    required this.text,
  });

  static const Color deepBlue =
  Color(0xFF064A86);

  static const Color greyText =
  Color(0xFF7A8499);

  @override
  Widget build(
      BuildContext context,
      ) {
    return Padding(
      padding:
      const EdgeInsets.only(
        bottom: 7,
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          const Padding(
            padding:
            EdgeInsets.only(
              top: 2,
            ),
            child: Icon(
              Icons.check_circle_outline,
              color: deepBlue,
              size: 17,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: greyText,
                fontSize: 11.5,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}