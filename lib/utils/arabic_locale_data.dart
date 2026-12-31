import 'package:intl/date_symbol_data_local.dart';

/// Loads the Arabic locale data used by the app's date and number formatters.
Future<void> initializeArabicDateFormatting() =>
    initializeDateFormatting('ar');
