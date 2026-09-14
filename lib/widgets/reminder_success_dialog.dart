import 'package:flutter/material.dart';

class ReminderSuccessDialog extends StatelessWidget {
  final String title;
  final String message;

  final String? primaryLabel;
  final String? primaryValue;

  final String? secondaryLabel;
  final String? secondaryValue;

  final String buttonText;

  const ReminderSuccessDialog({
    super.key,
    required this.title,
    required this.message,
    this.primaryLabel,
    this.primaryValue,
    this.secondaryLabel,
    this.secondaryValue,
    this.buttonText = 'Done',
  });

  static const Color _navy = Color(0xFF102257);
  static const Color _primaryBlue = Color(0xFF2E7CF6);
  static const Color _greyText = Color(0xFF61708F);
  static const Color _border = Color(0xFFE5EAF2);

  @override
  Widget build(BuildContext context) {
    final bool hasPrimaryInfo =
        primaryLabel != null &&
        primaryLabel!.trim().isNotEmpty &&
        primaryValue != null &&
        primaryValue!.trim().isNotEmpty;

    final bool hasSecondaryInfo =
        secondaryLabel != null &&
        secondaryLabel!.trim().isNotEmpty &&
        secondaryValue != null &&
        secondaryValue!.trim().isNotEmpty;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxWidth: 430),
        padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 30,
              offset: Offset(0, 14),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // =================================================
            // SUCCESS TIGER IMAGE
            // =================================================

            SizedBox(
              width: 142,
              height: 118,
              child: Image.asset(
                'assets/images/ky/reminder_success.png',
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(
                    Icons.check_circle_rounded,
                    size: 86,
                    color: Color(0xFF24B85A),
                  );
                },
              ),
            ),

            const SizedBox(height: 16),

            // =================================================
            // TITLE
            // =================================================
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Poppins',
                color: _navy,
                fontSize: 23,
                height: 1.2,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 10),

            // =================================================
            // MESSAGE
            // =================================================
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Poppins',
                color: _greyText,
                fontSize: 11.5,
                height: 1.55,
                fontWeight: FontWeight.w500,
              ),
            ),

            // =================================================
            // OPTIONAL INFORMATION
            // =================================================
            if (hasPrimaryInfo) ...[
              const SizedBox(height: 22),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F9FD),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _border),
                ),
                child: Column(
                  children: [
                    _ReminderSuccessInfoRow(
                      label: primaryLabel!.trim(),
                      value: primaryValue!.trim(),
                    ),

                    if (hasSecondaryInfo) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1, color: Color(0xFFE7ECF4)),
                      ),

                      _ReminderSuccessInfoRow(
                        label: secondaryLabel!.trim(),
                        value: secondaryValue!.trim(),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            const SizedBox(height: 22),

            // =================================================
            // DONE BUTTON
            // =================================================
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(17),
                  ),
                ),
                child: Text(
                  buttonText,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ===========================================================
// SHOW SUCCESS DIALOG
// ===========================================================

Future<void> showReminderSuccessDialog({
  required BuildContext context,
  required String title,
  required String message,
  String? primaryLabel,
  String? primaryValue,
  String? secondaryLabel,
  String? secondaryValue,
  String buttonText = 'Done',
  bool barrierDismissible = false,
}) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierColor: Colors.black.withValues(alpha: 0.58),
    builder: (dialogContext) {
      return ReminderSuccessDialog(
        title: title,
        message: message,
        primaryLabel: primaryLabel,
        primaryValue: primaryValue,
        secondaryLabel: secondaryLabel,
        secondaryValue: secondaryValue,
        buttonText: buttonText,
      );
    },
  );
}

// ===========================================================
// INFORMATION ROW
// ===========================================================

class _ReminderSuccessInfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _ReminderSuccessInfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 78,
          child: Text(
            label,
            style: const TextStyle(
              fontFamily: 'Poppins',
              color: Color(0xFF7A8499),
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),

        const SizedBox(width: 10),

        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontFamily: 'Poppins',
              color: Color(0xFF102257),
              fontSize: 11.5,
              height: 1.35,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}