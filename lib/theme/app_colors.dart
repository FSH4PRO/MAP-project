/// Backwards-compatible access to the shared colour palette.
///
/// New code should import app_theme.dart directly. Keeping this export avoids
/// defining a second, conflicting AppColors class for existing imports.
export 'app_theme.dart' show AppColors;
