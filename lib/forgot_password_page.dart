import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database/database_link.dart';

class ForgotPasswordPage extends StatefulWidget {
  final String initialEmail;

  const ForgotPasswordPage({
    super.key,
    this.initialEmail = '',
  });

  @override
  State<ForgotPasswordPage> createState() =>
      _ForgotPasswordPageState();
}

class _ForgotPasswordPageState
    extends State<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController emailController;

  bool isLoading = false;
  bool emailSent = false;

  static const Color navy =
  Color(0xFF064A86);

  static const Color lightBlue =
  Color(0xFFF3F8FF);

  static const Color orange =
  Color(0xFFFFB51B);

  static const Color greyText =
  Color(0xFF7A8499);

  @override
  void initState() {
    super.initState();

    // 如果 Login Page 已经输入 email，
    // 自动带进来。
    emailController = TextEditingController(
      text: widget.initialEmail.trim(),
    );
  }

  @override
  void dispose() {
    emailController.dispose();
    super.dispose();
  }

  // =========================================================
  // EMAIL VALIDATION
  // =========================================================

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Please enter your email.';
    }

    final emailRegex = RegExp(
      r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$",
    );

    if (!emailRegex.hasMatch(email)) {
      return 'Please enter a valid email address.';
    }

    return null;
  }

  // =========================================================
  // SEND RESET PASSWORD EMAIL
  // =========================================================

  Future<void> _sendResetLink() async {
    FocusScope.of(context).unfocus();

    final valid =
        _formKey.currentState?.validate() ?? false;

    if (!valid) {
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final email =
      emailController.text
          .trim()
          .toLowerCase();

      await DatabaseLink.client.auth
          .resetPasswordForEmail(
        email,

        // IMPORTANT:
        // 用户点 Email 的 link 后，
        // Supabase 会 redirect 回 Malaysia GO App。
        redirectTo:
        'malaysiago://reset-password',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        emailSent = true;
      });
    } on AuthException catch (e) {
      if (!mounted) {
        return;
      }

      String message = e.message;

      final lower =
      message.toLowerCase();

      if (lower.contains(
        'rate limit',
      ) ||
          lower.contains(
            'too many requests',
          )) {
        message =
        'Too many requests. Please try again later.';
      }

      _showErrorMessage(message);
    } catch (e) {
      debugPrint(
        'FORGOT PASSWORD ERROR: $e',
      );

      if (!mounted) {
        return;
      }

      _showErrorMessage(
        'Unable to send reset link. Please check your internet connection and try again.',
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
          SnackBarBehavior.floating,
          margin:
          const EdgeInsets.all(18),
          backgroundColor:
          const Color(
            0xFFD64545,
          ),
          shape:
          RoundedRectangleBorder(
            borderRadius:
            BorderRadius.circular(
              16,
            ),
          ),
          content: Row(
            children: [
              const Icon(
                Icons
                    .error_outline_rounded,
                color: Colors.white,
              ),

              const SizedBox(
                width: 10,
              ),

              Expanded(
                child: Text(
                  message,
                  style:
                  const TextStyle(
                    color: Colors.white,
                    fontWeight:
                    FontWeight.w600,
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
      filled: true,
      fillColor: lightBlue,
      contentPadding:
      const EdgeInsets.symmetric(
        vertical: 17,
      ),
      errorMaxLines: 2,
      border:
      OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(
          18,
        ),
        borderSide:
        BorderSide.none,
      ),
      enabledBorder:
      OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(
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
        BorderRadius.circular(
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
        BorderRadius.circular(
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
        BorderRadius.circular(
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

                // =========================================
                // BACK BUTTON
                // =========================================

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
                      BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors
                              .black
                              .withValues(
                            alpha: 0.08,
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
                  height: 20,
                ),

                // =========================================
                // ICON
                // =========================================

                Container(
                  width: 92,
                  height: 92,
                  decoration:
                  BoxDecoration(
                    shape:
                    BoxShape.circle,
                    color:
                    const Color(
                      0xFFEAF4FF,
                    ),
                    border:
                    Border.all(
                      color:
                      const Color(
                        0xFFCDE5FF,
                      ),
                    ),
                  ),
                  child:
                  const Icon(
                    Icons
                        .lock_reset_rounded,
                    color: navy,
                    size: 48,
                  ),
                ),

                const SizedBox(
                  height: 24,
                ),

                const Text(
                  'Forgot Password?',
                  textAlign:
                  TextAlign.center,
                  style: TextStyle(
                    color: navy,
                    fontSize: 29,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),

                const SizedBox(
                  height: 9,
                ),

                const Text(
                  'No worries! Enter your email address and we’ll send you a link to reset your password.',
                  textAlign:
                  TextAlign.center,
                  style: TextStyle(
                    color:
                    greyText,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),

                const SizedBox(
                  height: 32,
                ),

                if (!emailSent) ...[
                  // =====================================
                  // EMAIL LABEL
                  // =====================================

                  const Align(
                    alignment:
                    Alignment
                        .centerLeft,
                    child: Row(
                      children: [
                        Icon(
                          Icons
                              .email_outlined,
                          size: 19,
                          color: navy,
                        ),

                        SizedBox(
                          width: 7,
                        ),

                        Text(
                          'Email',
                          style:
                          TextStyle(
                            color: Color(
                              0xFF102A56,
                            ),
                            fontSize:
                            15,
                            fontWeight:
                            FontWeight
                                .w700,
                          ),
                        ),
                      ],
                    ),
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
                        .done,
                    autocorrect:
                    false,
                    enableSuggestions:
                    false,
                    validator:
                    _validateEmail,
                    onFieldSubmitted:
                        (_) {
                      if (!isLoading) {
                        _sendResetLink();
                      }
                    },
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
                    height: 26,
                  ),

                  // =====================================
                  // SEND BUTTON
                  // =====================================

                  SizedBox(
                    width:
                    double.infinity,
                    height: 54,
                    child:
                    ElevatedButton(
                      onPressed:
                      isLoading
                          ? null
                          : _sendResetLink,
                      style:
                      ElevatedButton
                          .styleFrom(
                        backgroundColor:
                        navy,
                        foregroundColor:
                        Colors.white,
                        disabledBackgroundColor:
                        navy.withValues(
                          alpha: 0.55,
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
                          : const Row(
                        mainAxisAlignment:
                        MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons
                                .send_rounded,
                            size:
                            19,
                          ),
                          SizedBox(
                            width:
                            8,
                          ),
                          Text(
                            'Send Reset Link',
                            style:
                            TextStyle(
                              fontSize:
                              16,
                              fontWeight:
                              FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                // =========================================
                // EMAIL SENT SUCCESS
                // =========================================

                if (emailSent) ...[
                  Container(
                    width:
                    double.infinity,
                    padding:
                    const EdgeInsets
                        .all(
                      22,
                    ),
                    decoration:
                    BoxDecoration(
                      color:
                      const Color(
                        0xFFF2F9FF,
                      ),
                      borderRadius:
                      BorderRadius
                          .circular(
                        22,
                      ),
                      border:
                      Border.all(
                        color:
                        const Color(
                          0xFFCFE7FF,
                        ),
                      ),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons
                              .mark_email_read_rounded,
                          size: 56,
                          color: navy,
                        ),

                        const SizedBox(
                          height: 14,
                        ),

                        const Text(
                          'Check Your Email',
                          textAlign:
                          TextAlign
                              .center,
                          style:
                          TextStyle(
                            color: navy,
                            fontSize:
                            20,
                            fontWeight:
                            FontWeight
                                .w800,
                          ),
                        ),

                        const SizedBox(
                          height: 8,
                        ),

                        Text(
                          'If an account exists for\n${emailController.text.trim()},\nyou will receive a password reset link.',
                          textAlign:
                          TextAlign
                              .center,
                          style:
                          const TextStyle(
                            color:
                            greyText,
                            fontSize:
                            13,
                            height:
                            1.5,
                          ),
                        ),

                        const SizedBox(
                          height: 18,
                        ),

                        const Text(
                          'Open the email and tap the reset link to create a new password.',
                          textAlign:
                          TextAlign
                              .center,
                          style:
                          TextStyle(
                            color:
                            greyText,
                            fontSize:
                            12,
                            height:
                            1.4,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(
                    height: 22,
                  ),

                  SizedBox(
                    width:
                    double.infinity,
                    height: 51,
                    child:
                    OutlinedButton(
                      onPressed: () {
                        setState(() {
                          emailSent =
                          false;
                        });
                      },
                      style:
                      OutlinedButton
                          .styleFrom(
                        foregroundColor:
                        navy,
                        side:
                        const BorderSide(
                          color: navy,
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
                        'Use Another Email',
                        style:
                        TextStyle(
                          fontWeight:
                          FontWeight
                              .w700,
                        ),
                      ),
                    ),
                  ),
                ],

                const SizedBox(
                  height: 28,
                ),

                Row(
                  mainAxisAlignment:
                  MainAxisAlignment
                      .center,
                  children: [
                    const Text(
                      'Remember your password?',
                      style:
                      TextStyle(
                        color:
                        greyText,
                        fontSize:
                        13,
                      ),
                    ),

                    TextButton(
                      onPressed:
                      isLoading
                          ? null
                          : () {
                        Navigator.pop(
                          context,
                        );
                      },
                      child:
                      const Text(
                        'Login',
                        style:
                        TextStyle(
                          color: navy,
                          fontWeight:
                          FontWeight
                              .w800,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(
                  height: 18,
                ),

                const Row(
                  mainAxisAlignment:
                  MainAxisAlignment
                      .center,
                  children: [
                    Icon(
                      Icons
                          .shield_outlined,
                      color: orange,
                      size: 17,
                    ),

                    SizedBox(
                      width: 6,
                    ),

                    Text(
                      'Your account security matters to us',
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