import 'package:flutter/material.dart';

class AppBackButton extends StatelessWidget {
  const AppBackButton({
    super.key,
    this.onTap,
  });

  final VoidCallback? onTap;

  // ============================================================
  // GLOBAL BACK BUTTON STYLE
  // ============================================================

  static const double size = 52;
  static const double iconSize = 34;

  // ============================================================
  // GLOBAL TOP-LEFT POSITION
  // ============================================================

  static const double top = 8;
  static const double left = 18;

  static const Color iconColor =
  Color(0xFF1687F8);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap ??
                () {
              Navigator.of(context).maybePop();
            },
        customBorder: const CircleBorder(),
        child: Ink(
          width: size,
          height: size,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color(0x26000000),
                blurRadius: 8,
                offset: Offset(
                  0,
                  3,
                ),
              ),
            ],
          ),
          child: const Center(
            child: Icon(
              Icons.arrow_back_rounded,
              color: iconColor,
              size: iconSize,
            ),
          ),
        ),
      ),
    );
  }
}
