/// Centralized strings for localization support
/// All UI text should be referenced from this class
abstract class AppStrings {
  // App
  static const String appName = 'SecureCall';
  static const String appTagline = 'Secure P2P Video Calls';
  
  // Auth
  static const String login = 'Login';
  static const String register = 'Register';
  static const String logout = 'Logout';
  static const String username = 'Username';
  static const String password = 'Password';
  static const String confirmPassword = 'Confirm Password';
  static const String fullName = 'Full Name';
  static const String displayName = 'Display Name';
  static const String createAccount = 'Create Account';
  static const String alreadyHaveAccount = 'Already have an account?';
  static const String dontHaveAccount = "Don't have an account?";
  static const String forgotPassword = 'Forgot Password?';
  static const String noAccount = "Don't have an account?";
  static const String hasAccount = 'Already have an account?';
  
  // Auth hints
  static const String usernameHint = 'Enter your username (min 3 characters)';
  static const String passwordHint = 'Enter your password';
  static const String displayNameHint = 'Enter your display name (min 2 characters)';
  static const String createPasswordHint = 'Create a strong password (min 8 characters)';
  static const String confirmPasswordHint = 'Confirm your password';
  
  // Validation errors
  static const String usernameRequired = 'Please enter your username';
  static const String passwordRequired = 'Please enter your password';
  static const String nameRequired = 'Please enter your name';
  static const String displayNameRequired = 'Please enter your display name';
  static const String displayNameTooShort = 'Display name must be at least 2 characters';
  static const String usernameTooShort = 'Username must be at least 3 characters';
  static const String usernameInvalid = 'Username can only contain letters, numbers, and underscores';
  static const String passwordTooShort = 'Password must be at least 8 characters';
  static const String passwordsDoNotMatch = 'Passwords do not match';
  static const String confirmPasswordRequired = 'Please confirm your password';
  
  // Server validation errors
  static const String validationFailed = 'Validation failed';
  static const String invalidCredentials = 'Invalid username or password';
  static const String usernameAlreadyTaken = 'This username is already taken';
  static const String registrationFailed = 'Registration failed. Please check your input.';
  static const String loginFailed = 'Login failed. Please check your credentials.';
  
  // Network errors
  static const String connectionError = 'Connection error. Please try again.';
  static const String serverError = 'Server error. Please try again later.';
  static const String usernameTaken = 'Username already taken';
  static const String sessionExpired = 'Session expired. Please login again.';
  static const String networkUnavailable = 'Network unavailable';
  
  // Navigation & Tabs
  static const String contacts = 'Contacts';
  static const String chats = 'Chats';
  static const String calls = 'Calls';
  
  // Empty states
  static const String noContactsYet = 'No contacts yet';
  static const String addContactsToStartCalling = 'Add contacts to start calling';
  static const String noChatsYet = 'No conversations yet';
  static const String startNewChat = 'Start a new chat to begin';
  static const String noCallsYet = 'No calls yet';
  static const String makeFirstCall = 'Make your first secure call';
  static const String noChatsTitle = 'No chats yet';
  static const String noChatsSubtitle = 'Start a conversation with someone';
  static const String noCallsTitle = 'No calls yet';
  static const String noCallsSubtitle = 'Your call history will appear here';
  static const String noContactsTitle = 'No contacts yet';
  static const String noContactsSubtitle = 'Add contacts to start chatting and calling';
  static const String startChat = 'Start Chat';
  static const String addContact = 'Add Contact';
  
  // Search
  static const String search = 'Search';
  static const String searchUsers = 'Search users...';
  
  // Chat
  static const String message = 'Message';
  static const String typeMessage = 'Type a message...';
  static const String noMessagesYet = 'No messages yet';
  static const String sendMessageToStart = 'Send a message to start the conversation';
  static const String endToEndEncrypted = 'End-to-end encrypted';
  static const String encryptionInfo = 'Messages are end-to-end encrypted. No one outside of this chat can read them.';
  static const String delivered = 'Delivered';
  static const String read = 'Read';
  static const String today = 'Today';
  static const String yesterday = 'Yesterday';
  
  // Calls
  static const String incomingCall = 'Incoming call...';
  static const String calling = 'Calling...';
  static const String connecting = 'Connecting...';
  static const String callEnded = 'Call ended';
  static const String accept = 'Accept';
  static const String decline = 'Decline';
  static const String cancel = 'Cancel';
  static const String endCall = 'End';
  static const String mute = 'Mute';
  static const String unmute = 'Unmute';
  static const String cameraOn = 'Camera On';
  static const String cameraOff = 'Camera Off';
  static const String speaker = 'Speaker';
  static const String earpiece = 'Earpiece';
  static const String flip = 'Flip';
  static const String videoCall = 'Video Call';
  static const String audioCall = 'Audio Call';
  
  // Profile
  static const String profile = 'Profile';
  static const String editProfile = 'Edit Profile';
  static const String changePassword = 'Change Password';
  static const String settings = 'Settings';
  static const String about = 'About';
  static const String privacyPolicy = 'Privacy Policy';
  static const String termsOfService = 'Terms of Service';
  
  // Security
  static const String securityInfo = 'Your messages and calls are protected with end-to-end encryption.';
  static const String verifyIdentity = 'Verify Identity';
  static const String securityCode = 'Security Code';
  
  // General
  static const String ok = 'OK';
  static const String cancel2 = 'Cancel';
  static const String save = 'Save';
  static const String delete = 'Delete';
  static const String retry = 'Retry';
  static const String loading = 'Loading...';
  static const String error = 'Error';
  static const String success = 'Success';
  static const String warning = 'Warning';
  static const String info = 'Info';
  static const String close = 'Close';
  static const String back = 'Back';
  static const String next = 'Next';
  static const String done = 'Done';
  static const String userNotOnline = 'User is not online';
  static const String messageNotFound = 'Message not found';
}
