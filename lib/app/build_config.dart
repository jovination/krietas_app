/// What this build was set up with. Each feature stays off until its values
/// are given: flutter build … --dart-define-from-file=config/release.json
abstract final class BuildConfig {
  /// Where crash reports go.
  static const sentry = String.fromEnvironment('SENTRY_DSN');

  /// Passkeys need krietas.com to name this app first, see config/README.md.
  static const passkeys = bool.fromEnvironment('KRIETAS_PASSKEYS');

  /// Without the admin pages, admins are sent to krietas.com.
  static const admin = bool.fromEnvironment(
    'KRIETAS_ADMIN',
    defaultValue: true,
  );

  // The Firebase project that delivers push notifications.
  static const firebaseProject = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const firebaseSender = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const firebaseAndroidApp = String.fromEnvironment(
    'FIREBASE_ANDROID_APP_ID',
  );
  static const firebaseAndroidKey = String.fromEnvironment(
    'FIREBASE_ANDROID_API_KEY',
  );
  static const firebaseIosApp = String.fromEnvironment('FIREBASE_IOS_APP_ID');
  static const firebaseIosKey = String.fromEnvironment('FIREBASE_IOS_API_KEY');
}
