import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/theme_service.dart';

class AppTheme {
  AppTheme._();

  static const Color primaryColor = ThemeService.primary;
  static const Color secondaryColor = ThemeService.secondary;
  static const Color tertiaryColor = ThemeService.tertiary;

  static const SystemUiOverlayStyle lightOverlay = ThemeService.lightOverlay;
  static const SystemUiOverlayStyle darkOverlay = ThemeService.darkOverlay;

  static ThemeData get lightTheme => ThemeService.lightTheme;
  static ThemeData get darkTheme => ThemeService.darkTheme;
}
