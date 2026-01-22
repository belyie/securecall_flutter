/// Utility class for formatting error messages
class ErrorFormatter {
  /// Format error message to be user-friendly
  static String format(String message) {
    // Handle validation errors from server
    if (message.contains('validation failed')) {
      // Extract details if available
      if (message.contains('\n')) {
        final parts = message.split('\n');
        if (parts.length > 1) {
          return _formatValidationDetails(parts[1]);
        }
      }
      return 'Please check your input and try again';
    }
    
    // Handle common validation errors
    final lowerMessage = message.toLowerCase();
    
    // Password validation
    if (lowerMessage.contains('password')) {
      if (lowerMessage.contains('min') || lowerMessage.contains('8')) {
        return 'Password must be at least 8 characters';
      }
      if (lowerMessage.contains('required')) {
        return 'Password is required';
      }
    }
    
    // Username validation
    if (lowerMessage.contains('username')) {
      if (lowerMessage.contains('min') || lowerMessage.contains('3')) {
        return 'Username must be at least 3 characters';
      }
      if (lowerMessage.contains('required')) {
        return 'Username is required';
      }
      if (lowerMessage.contains('taken') || lowerMessage.contains('already')) {
        return 'This username is already taken. Please choose another one.';
      }
      if (lowerMessage.contains('invalid')) {
        return 'Username can only contain letters, numbers, and underscores';
      }
    }
    
    // Name validation
    if (lowerMessage.contains('name')) {
      if (lowerMessage.contains('min') || lowerMessage.contains('1')) {
        return 'Name must be at least 1 character';
      }
      if (lowerMessage.contains('required')) {
        return 'Name is required';
      }
    }
    
    // Handle invalid credentials
    if (lowerMessage.contains('invalid credentials') ||
        (lowerMessage.contains('invalid') && 
         (lowerMessage.contains('username') || lowerMessage.contains('password')))) {
      return 'Invalid username or password. Please check your credentials and try again.';
    }
    
    // Handle network errors
    if (lowerMessage.contains('connection') || 
        lowerMessage.contains('network') ||
        lowerMessage.contains('timeout')) {
      return 'Connection error. Please check your internet connection and try again.';
    }
    
    // Handle server errors
    if (lowerMessage.contains('server error') ||
        lowerMessage.contains('internal server')) {
      return 'Server error. Please try again later.';
    }
    
    // Return original message if no specific formatting needed
    return message;
  }
  
  /// Format validation details from server response
  static String _formatValidationDetails(String details) {
    final lowerDetails = details.toLowerCase();
    
    // Parse common validation error patterns
    if (lowerDetails.contains('username')) {
      if (lowerDetails.contains('min')) {
        return 'Username must be at least 3 characters';
      }
      if (lowerDetails.contains('required')) {
        return 'Username is required';
      }
    }
    
    if (lowerDetails.contains('password')) {
      if (lowerDetails.contains('min')) {
        return 'Password must be at least 8 characters';
      }
      if (lowerDetails.contains('required')) {
        return 'Password is required';
      }
    }
    
    if (lowerDetails.contains('name')) {
      if (lowerDetails.contains('min')) {
        return 'Name must be at least 1 character';
      }
      if (lowerDetails.contains('required')) {
        return 'Name is required';
      }
    }
    
    // Return formatted details or original if can't parse
    return details.trim();
  }
  
  /// Check if error is a validation error
  static bool isValidationError(String message) {
    final lowerMessage = message.toLowerCase();
    return lowerMessage.contains('validation') ||
           lowerMessage.contains('required') ||
           lowerMessage.contains('min') ||
           lowerMessage.contains('invalid') ||
           lowerMessage.contains('must be');
  }
  
  /// Check if error is a network error
  static bool isNetworkError(String message) {
    final lowerMessage = message.toLowerCase();
    return lowerMessage.contains('connection') ||
           lowerMessage.contains('network') ||
           lowerMessage.contains('timeout') ||
           lowerMessage.contains('unreachable');
  }
  
  /// Get error type for styling
  static ErrorType getErrorType(String message) {
    if (isValidationError(message)) {
      return ErrorType.validation;
    }
    if (isNetworkError(message)) {
      return ErrorType.network;
    }
    return ErrorType.general;
  }
}

/// Error types for different styling
enum ErrorType {
  validation,
  network,
  general,
}
