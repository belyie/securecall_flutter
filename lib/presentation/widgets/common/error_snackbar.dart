import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/error_formatter.dart';

/// Helper class for showing snackbars
abstract class AppSnackBar {
  /// Show error message with improved formatting for validation errors
  static void showError(BuildContext context, String message) {
    // Format error message using ErrorFormatter
    final formattedMessage = ErrorFormatter.format(message);
    final errorType = ErrorFormatter.getErrorType(message);
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: _buildErrorContent(formattedMessage, errorType),
        backgroundColor: _getErrorColor(errorType),
        behavior: SnackBarBehavior.floating,
        duration: _getErrorDuration(errorType),
        action: SnackBarAction(
          label: 'OK',
          textColor: Colors.white,
          onPressed: () {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
          },
        ),
      ),
    );
  }
  
  /// Get error color based on error type
  static Color _getErrorColor(ErrorType errorType) {
    switch (errorType) {
      case ErrorType.validation:
        return Colors.orange.shade700; // Orange for validation errors
      case ErrorType.network:
        return Colors.blue.shade700; // Blue for network errors
      case ErrorType.server:
        return Colors.red.shade800; // Dark red for server errors
      case ErrorType.general:
        return AppColors.error; // Red for general errors
    }
  }
  
  /// Get error duration based on error type
  static Duration _getErrorDuration(ErrorType errorType) {
    switch (errorType) {
      case ErrorType.validation:
        return const Duration(seconds: 5); // Longer for validation errors
      case ErrorType.network:
        return const Duration(seconds: 4);
      case ErrorType.server:
        return const Duration(seconds: 6); // Longer for server errors to read recommendations
      case ErrorType.general:
        return const Duration(seconds: 4);
    }
  }

  /// Build error content widget - supports multi-line messages
  static Widget _buildErrorContent(String message, ErrorType errorType) {
    return _ErrorContent(
      message: message,
      errorType: errorType,
    );
  }

  static void showSuccess(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  static void showInfo(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.info,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }
  
  /// Show validation error with specific field information
  static void showValidationError(
    BuildContext context, {
    String? field,
    required String message,
  }) {
    final fullMessage = field != null 
        ? '$field: $message'
        : message;
    
    showError(context, fullMessage);
  }
}

/// Error content widget - supports multi-line messages
class _ErrorContent extends StatelessWidget {
  final String message;
  final ErrorType errorType;

  const _ErrorContent({
    required this.message,
    required this.errorType,
  });

  @override
  Widget build(BuildContext context) {
    // Add icon based on error type
    final Widget icon;
    switch (errorType) {
      case ErrorType.validation:
        icon = const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 20);
        break;
      case ErrorType.network:
        icon = const Icon(Icons.wifi_off_rounded, color: Colors.white, size: 20);
        break;
      case ErrorType.server:
        icon = const Icon(Icons.dns_outlined, color: Colors.white, size: 20);
        break;
      case ErrorType.general:
        icon = const Icon(Icons.error_outline_rounded, color: Colors.white, size: 20);
        break;
    }
    
    // If message is short, use simple Row with icon
    if (message.length < 100) {
      return Row(
        children: [
          icon,
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      );
    }
    
    // For longer messages, use scrollable text
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: icon,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 100),
            child: SingleChildScrollView(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
