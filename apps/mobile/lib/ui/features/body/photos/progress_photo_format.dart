import '../../../../domain/models/body/progress_photo.dart';
import '../../../core/german_date_time.dart';

const progressPhotosTitle = 'Fortschrittsfotos';

/// „12. Dez.“; außerhalb des Jahres von [today] mit Jahr.
String formatPhotoDate(String localDate, DateTime today) =>
    formatGermanDate(DateTime.parse(localDate), today: today);

const progressPhotosLoadError = 'Die Fotos konnten nicht geladen werden.';

/// Für VoiceOver: „Vorne, Samstag, 12. Dezember“. Nie Bildinhalte.
String describePhoto(
  ProgressPhotoPose pose,
  String localDate,
  DateTime today,
) =>
    '${pose.label}, '
    '${formatGermanLongDate(DateTime.parse(localDate), today: today)}';

/// Untertitel im Check-in-Tab: „3 Tage · zuletzt 12. Dez.“.
String formatPhotoSummary(List<String> days, DateTime today) {
  if (days.isEmpty) return 'Nur auf diesem iPhone';
  final count = days.length == 1 ? '1 Tag' : '${days.length} Tage';
  return '$count · zuletzt ${formatPhotoDate(days.first, today)}';
}
