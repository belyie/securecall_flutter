import 'package:flutter/material.dart';

/// Application color palette
abstract class AppColors {
  // Primary colors
  static const Color primary = Color(0xFF6C63FF);
  static const Color primaryLight = Color(0xFF9D97FF);
  static const Color primaryDark = Color(0xFF4A42CC);
  
  // Secondary colors
  static const Color secondary = Color(0xFF03DAC6);
  static const Color secondaryLight = Color(0xFF66FFF8);
  static const Color secondaryDark = Color(0xFF00A896);
  
  // Accent colors
  static const Color accent = Color(0xFFFF6B6B);
  static const Color accentLight = Color(0xFFFF9E9E);
  static const Color accentDark = Color(0xFFCC5555);
  
  // Semantic colors
  static const Color success = Color(0xFF4CAF50);
  static const Color successLight = Color(0xFF80E27E);
  static const Color successDark = Color(0xFF087F23);
  
  static const Color warning = Color(0xFFFFC107);
  static const Color warningLight = Color(0xFFFFF350);
  static const Color warningDark = Color(0xFFC79100);
  
  static const Color error = Color(0xFFCF6679);
  static const Color errorLight = Color(0xFFFF99A9);
  static const Color errorDark = Color(0xFF9B374D);
  
  static const Color info = Color(0xFF2196F3);
  static const Color infoLight = Color(0xFF64B5F6);
  static const Color infoDark = Color(0xFF1565C0);
  
  // Dark theme colors
  static const Color backgroundDark = Color(0xFF121212);
  static const Color surfaceDark = Color(0xFF1E1E1E);
  static const Color cardDark = Color(0xFF2D2D2D);
  static const Color dividerDark = Color(0xFF3D3D3D);
  
  // Light theme colors
  static const Color backgroundLight = Color(0xFFF5F5F5);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color dividerLight = Color(0xFFE0E0E0);
  
  // Text colors
  static const Color textPrimaryDark = Color(0xFFFFFFFF);
  static const Color textSecondaryDark = Color(0xB3FFFFFF);
  static const Color textDisabledDark = Color(0x61FFFFFF);
  
  static const Color textPrimaryLight = Color(0xFF212121);
  static const Color textSecondaryLight = Color(0xFF757575);
  static const Color textDisabledLight = Color(0xFFBDBDBD);
  
  // Chat bubble colors
  static const Color myMessageBubble = primary;
  static const Color otherMessageBubble = cardDark;
  
  // Call colors
  static const Color callAccept = success;
  static const Color callDecline = error;
  static const Color callControlBackground = Color(0x4DFFFFFF);
  
  // Online status
  static const Color online = success;
  static const Color offline = Color(0xFF9E9E9E);
  static const Color busy = warning;
}
