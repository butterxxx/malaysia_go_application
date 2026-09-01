import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'terms_and_conditions_page.dart';
import 'database/database_link.dart';

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController nameController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController confirmPasswordController =
  TextEditingController();

  bool obscurePassword = true;
  bool obscureConfirmPassword = true;
  bool agreeTerms = false;
  bool isLoading = false;

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    final name = value?.trim() ?? '';

    if (name.isEmpty) {
      return 'Please enter your full name.';
    }

    if (name.length < 2) {
      return 'Full name must be at least 2 characters.';
    }

    if (RegExp(r'^\d+$').hasMatch(name)) {
      return 'Please enter a valid full name.';
    }

    return null;
  }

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

  String? _validatePassword(String? value) {
    final password = value ?? '';

    if (password.isEmpty) {
      return 'Please create a password.';
    }

    if (password.length < 8) {
      return 'Password must be at least 8 characters.';
    }

    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      return 'Include at least one uppercase letter.';
    }

    if (!RegExp(r'[a-z]').hasMatch(password)) {
      return 'Include at least one lowercase letter.';
    }

    if (!RegExp(r'[0-9]').hasMatch(password)) {
      return 'Include at least one number.';
    }

    if (!RegExp(
      r'''[!@#$%^&*(),.?":{}|<>_\-+=/\\]''',
    ).hasMatch(password)) {
      return 'Include at least one special character.';
    }

    return null;
  }

  String? _validateConfirmPassword(String? value) {
    final confirmPassword = value ?? '';

    if (confirmPassword.isEmpty) {
      return 'Please confirm your password.';
    }

    if (confirmPassword != passwordController.text) {
      return 'Passwords do not match.';
    }

    return null;
  }

  Future<void> _signUp() async {
    FocusScope.of(context).unfocus();

    final isFormValid =
        _formKey.currentState?.validate() ?? false;

    if (!isFormValid) return;

    if (!agreeTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please agree to the Terms & Conditions and Privacy Policy.',
          ),
        ),
      );
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final fullName = nameController.text.trim();
      final email =
      emailController.text.trim().toLowerCase();
      final password = passwordController.text;

      final AuthResponse response =
      await DatabaseLink.client.auth.signUp(
        email: email,
        password: password,
        data: {
          'full_name': fullName,
        },
      );

      final user = response.user;

      if (user == null) {
        throw const AuthException(
          'Unable to create your account. Please try again.',
        );
      }

      // Email confirmation is OFF in this project.
      // Supabase normally creates a session immediately after sign-up.
      //
      // You want:
      // Sign Up -> return to Login -> user logs in manually.
      //
      // Therefore sign out the newly-created sign-up session first.
      await DatabaseLink.client.auth.signOut();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Account created successfully! Please login.',
          ),
        ),
      );

      // IMPORTANT:
      // LoginPage opened SignUpPage using Navigator.push().
      // So simply pop back to that SAME LoginPage.
      // Do NOT create another LoginPage route.
      Navigator.pop(context);
    } on AuthException catch (e) {
      if (!mounted) return;

      String message = e.message;
      final lowerMessage = message.toLowerCase();

      if (lowerMessage.contains('already registered') ||
          lowerMessage.contains('already exists') ||
          lowerMessage.contains('user already registered')) {
        message =
        'An account with this email already exists.';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      debugPrint('Sign up error: $e');

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Something went wrong. Please check your internet connection and try again.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF064A86);
    const greyText = Color(0xFF7A8499);
    const orange = Color(0xFFFFB51B);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding:
          const EdgeInsets.symmetric(horizontal: 26),
          child: Form(
            key: _formKey,
            autovalidateMode:
            AutovalidateMode.onUserInteraction,
            child: Column(
              children: [
                const SizedBox(height: 14),

                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color:
                          Colors.black.withValues(
                            alpha: 0.08,
                          ),
                          blurRadius: 12,
                          offset:
                          const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: IconButton(
                      onPressed: isLoading
                          ? null
                          : () {
                        Navigator.pop(context);
                      },
                      icon: const Icon(
                        Icons.arrow_back,
                        color: navy,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                const Text(
                  'Create Account',
                  style: TextStyle(
                    color: navy,
                    fontSize: 29,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 6),

                const Text(
                  'Join Malaysia GO and start exploring!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: greyText,
                    fontSize: 14,
                  ),
                ),

                const SizedBox(height: 26),

                const _InputLabel(
                  icon: Icons.person_outline,
                  title: 'Full Name',
                ),

                const SizedBox(height: 8),

                TextFormField(
                  controller: nameController,
                  textCapitalization:
                  TextCapitalization.words,
                  textInputAction:
                  TextInputAction.next,
                  validator: _validateName,
                  decoration: _inputDecoration(
                    hintText:
                    'Enter your full name',
                    icon: Icons.person_outline,
                  ),
                ),

                const SizedBox(height: 18),

                const _InputLabel(
                  icon: Icons.email_outlined,
                  title: 'Email',
                ),

                const SizedBox(height: 8),

                TextFormField(
                  controller: emailController,
                  keyboardType:
                  TextInputType.emailAddress,
                  textInputAction:
                  TextInputAction.next,
                  autocorrect: false,
                  enableSuggestions: false,
                  validator: _validateEmail,
                  decoration: _inputDecoration(
                    hintText: 'Enter your email',
                    icon: Icons.email_outlined,
                  ),
                ),

                const SizedBox(height: 18),

                const _InputLabel(
                  icon: Icons.lock_outline,
                  title: 'Password',
                ),

                const SizedBox(height: 8),

                TextFormField(
                  controller: passwordController,
                  obscureText: obscurePassword,
                  textInputAction:
                  TextInputAction.next,
                  validator: _validatePassword,
                  onChanged: (_) {
                    if (confirmPasswordController
                        .text.isNotEmpty) {
                      _formKey.currentState
                          ?.validate();
                    }
                  },
                  decoration: _inputDecoration(
                    hintText:
                    'Create a password',
                    icon: Icons.lock_outline,
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() {
                          obscurePassword =
                          !obscurePassword;
                        });
                      },
                      icon: Icon(
                        obscurePassword
                            ? Icons
                            .visibility_off_outlined
                            : Icons
                            .visibility_outlined,
                        color: greyText,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 7),

                const Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding:
                    EdgeInsets.only(left: 4),
                    child: Text(
                      'Use 8+ characters with uppercase, lowercase, number and special character.',
                      style: TextStyle(
                        color:
                        Color(0xFF8E99AE),
                        fontSize: 11,
                        height: 1.25,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                const _InputLabel(
                  icon: Icons.lock_reset_outlined,
                  title: 'Confirm Password',
                ),

                const SizedBox(height: 8),

                TextFormField(
                  controller:
                  confirmPasswordController,
                  obscureText:
                  obscureConfirmPassword,
                  textInputAction:
                  TextInputAction.done,
                  validator:
                  _validateConfirmPassword,
                  onFieldSubmitted: (_) {
                    if (!isLoading) {
                      _signUp();
                    }
                  },
                  decoration: _inputDecoration(
                    hintText:
                    'Re-enter your password',
                    icon: Icons.lock_outline,
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() {
                          obscureConfirmPassword =
                          !obscureConfirmPassword;
                        });
                      },
                      icon: Icon(
                        obscureConfirmPassword
                            ? Icons
                            .visibility_off_outlined
                            : Icons
                            .visibility_outlined,
                        color: greyText,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                Row(
                  crossAxisAlignment:
                  CrossAxisAlignment.center,
                  children: [
                    Checkbox(
                      value: agreeTerms,
                      activeColor: navy,
                      onChanged: isLoading
                          ? null
                          : (value) {
                        setState(() {
                          agreeTerms =
                              value ?? false;
                        });
                      },
                    ),
                    Expanded(
                      child: Wrap(
                        crossAxisAlignment:
                        WrapCrossAlignment.center,
                        children: [
                          const Text(
                            'I agree to the ',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: greyText,
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                  const TermsConditionsPage(),
                                ),
                              );
                            },
                            child: const Text(
                              'Terms & Conditions',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: navy,
                                fontWeight:
                                FontWeight.w800,
                                decoration:
                                TextDecoration
                                    .underline,
                              ),
                            ),
                          ),
                          const Text(
                            ' and Privacy Policy.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: greyText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed:
                    isLoading ? null : _signUp,
                    style:
                    ElevatedButton.styleFrom(
                      backgroundColor: navy,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor:
                      navy.withValues(
                        alpha: 0.55,
                      ),
                      elevation: 5,
                      shadowColor:
                      const Color(0x55064A86),
                      shape:
                      RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius.circular(
                          28,
                        ),
                      ),
                    ),
                    child: isLoading
                        ? const SizedBox(
                      width: 23,
                      height: 23,
                      child:
                      CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                        : const Text(
                      'Sign Up',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 22),

                const Row(
                  children: [
                    Expanded(
                      child: Divider(
                        color:
                        Color(0xFFE5E7EB),
                      ),
                    ),
                    Padding(
                      padding:
                      EdgeInsets.symmetric(
                        horizontal: 12,
                      ),
                      child: Text(
                        'or',
                        style: TextStyle(
                          color: greyText,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Divider(
                        color:
                        Color(0xFFE5E7EB),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                Container(
                  width: double.infinity,
                  padding:
                  const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color:
                    const Color(0xFFFFFAED),
                    borderRadius:
                    BorderRadius.circular(18),
                    border: Border.all(
                      color:
                      const Color(0xFFFFE5A3),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment:
                    MainAxisAlignment.center,
                    children: [
                      const Text(
                        'Already have an account?',
                        style: TextStyle(
                          color: greyText,
                          fontSize: 14,
                        ),
                      ),
                      TextButton(
                        onPressed: isLoading
                            ? null
                            : () {
                          // LoginPage is already below this page.
                          // Go back instead of creating another route.
                          Navigator.pop(
                            context,
                          );
                        },
                        child: const Text(
                          'Login',
                          style: TextStyle(
                            color: navy,
                            fontWeight:
                            FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                const Row(
                  mainAxisAlignment:
                  MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.explore_outlined,
                      color: orange,
                      size: 18,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Start your Malaysia adventure today!',
                      style: TextStyle(
                        color: greyText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hintText,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    const navy = Color(0xFF064A86);

    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(
        color: Color(0xFFADB5C4),
      ),
      prefixIcon: Icon(
        icon,
        color: navy,
      ),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: const Color(0xFFF3F8FF),
      contentPadding:
      const EdgeInsets.symmetric(
        vertical: 17,
      ),
      errorMaxLines: 2,
      border: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(18),
        borderSide: const BorderSide(
          color: Color(0xFFE5EEFA),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(18),
        borderSide: const BorderSide(
          color: navy,
          width: 1.4,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(18),
        borderSide: const BorderSide(
          color: Colors.redAccent,
          width: 1.2,
        ),
      ),
      focusedErrorBorder:
      OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(18),
        borderSide: const BorderSide(
          color: Colors.redAccent,
          width: 1.4,
        ),
      ),
    );
  }
}

class _InputLabel extends StatelessWidget {
  final IconData icon;
  final String title;

  const _InputLabel({
    required this.icon,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 19,
          color: const Color(0xFF064A86),
        ),
        const SizedBox(width: 7),
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFF102A56),
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
