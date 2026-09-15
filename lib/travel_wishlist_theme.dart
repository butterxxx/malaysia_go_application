import 'package:flutter/material.dart';

class WishlistTheme {
  WishlistTheme._();

  static const Color blue = Color(0xFF1155F5);
  static const Color blue2 = Color(0xFF168EF1);
  static const Color navy = Color(0xFF07156A);
  static const Color background = Color(0xFFF4F8FF);
  static const Color card = Colors.white;
  static const Color muted = Color(0xFF63718F);
  static const Color border = Color(0xFFDCE7FB);
  static const Color gold = Color(0xFFFFB20F);
  static const Color green = Color(0xFF20A451);

  static const LinearGradient headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF0B5FEA),
      Color(0xFF159AF4),
    ],
  );

  static BoxDecoration cardDecoration({
    double radius = 22,
  }) {
    return BoxDecoration(
      color: card,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: border,
      ),
      boxShadow: const [
        BoxShadow(
          color: Color(0x12000000),
          blurRadius: 16,
          offset: Offset(0, 6),
        ),
      ],
    );
  }

  static TextStyle title({
    double size = 22,
  }) {
    return TextStyle(
      fontFamily: 'Poppins',
      color: navy,
      fontSize: size,
      height: 1.15,
      fontWeight: FontWeight.w800,
    );
  }

  static const TextStyle body = TextStyle(
    fontFamily: 'Poppins',
    color: muted,
    fontSize: 12.5,
    height: 1.45,
    fontWeight: FontWeight.w500,
  );
}