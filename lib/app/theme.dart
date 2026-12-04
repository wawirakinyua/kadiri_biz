import 'package:flutter/material.dart';

class AppColors {
  static const yellow = Color(0xFFFFD84D);
  static const yellowSoft = Color(0xFFFFF3C4);
  static const green = Color(0xFF2E9E5B);
  static const greenDeep = Color(0xFF1F5E3A);
  static const greenSoft = Color(0xFFDDF3E4);
  static const red = Color(0xFFE5484D);
  static const redSoft = Color(0xFFFDE3E4);
  static const ink = Color(0xFF1B1B1B);
  static const muted = Color(0xFF7A7A7A);
  static const bg = Color(0xFFF6F6F4);
  static const shadow = Color(0x14000000);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: AppColors.yellow).copyWith(
    primary: AppColors.yellow,
    onPrimary: AppColors.ink,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      foregroundColor: AppColors.ink,
      titleTextStyle: TextStyle(color: AppColors.ink, fontSize: 18, fontWeight: FontWeight.w700),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.yellow,
        foregroundColor: AppColors.ink,
        disabledBackgroundColor: const Color(0xFFEDE8D0),
        disabledForegroundColor: const Color(0xFFA8A38C),
        minimumSize: const Size.fromHeight(56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.ink, width: 1.5),
      ),
    ),
  );
}

/// Icons a trader can give to an item. The text on the left is what is stored.
const Map<String, IconData> kItemIcons = {
  'shopping_bag': Icons.shopping_bag,
  'grocery': Icons.local_grocery_store,
  'bread': Icons.bakery_dining,
  'egg': Icons.egg_alt,
  'fish': Icons.set_meal,
  'food': Icons.lunch_dining,
  'drink': Icons.local_drink,
  'clothes': Icons.checkroom,
  'vegetable': Icons.eco,
  'icecream': Icons.icecream,
  'coffee': Icons.local_cafe,
  'cake': Icons.cake,
  'water': Icons.water_drop,
  'rice': Icons.rice_bowl,
  'restaurant': Icons.restaurant,
  'tag': Icons.sell,
};

IconData iconFor(String name) => kItemIcons[name] ?? Icons.shopping_bag;
