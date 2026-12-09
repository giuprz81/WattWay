import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const Color green = Color(0xFF16734A);
  static const Color darkGreen = Color(0xFF105838);
  static const Color background = Color(0xFFF4F7F4);

  static ThemeData get light => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: green,
      brightness: Brightness.light,
    ),
    scaffoldBackgroundColor: background,
    appBarTheme: const AppBarTheme(
      backgroundColor: background,
      foregroundColor: Color(0xFF19352A),
      elevation: 0,
      centerTitle: false,
    ),
  );
}
