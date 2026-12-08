// Copy this file to config.dart (git-ignored) and fill in your own values.
/// Paste the values from your Firebase console (Project settings > Your apps).
/// While [apiKey] still starts with "YOUR", the app runs in demo mode with a
/// pretend box, so every screen works without Firebase or hardware.
class AppConfig {
  static const apiKey = 'YOUR_FIREBASE_WEB_API_KEY';
  static const appId = 'YOUR_APP_ID';
  static const messagingSenderId = 'YOUR_SENDER_ID';
  static const projectId = 'YOUR_PROJECT_ID';
  static const authDomain = 'YOUR-PROJECT.firebaseapp.com';
  static const databaseUrl =
      'https://YOUR-PROJECT-default-rtdb.asia-southeast1.firebasedatabase.app';

  static bool get demoMode => apiKey.startsWith('YOUR');
}
