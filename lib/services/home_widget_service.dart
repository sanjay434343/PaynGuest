import 'package:home_widget/home_widget.dart';

/// Syncs today's motivational quote and the latest PG added to the
/// Android Home Screen Widget (`PaynGuestWidgetProvider`).
class HomeWidgetService {
  HomeWidgetService._();

  static final HomeWidgetService instance = HomeWidgetService._();
  static const String _androidWidgetName = 'PaynGuestWidgetProvider';

  Future<void> updateWidget({
    required String quote,
    String? latestPgName,
  }) async {
    try {
      await HomeWidget.saveWidgetData<String>('daily_quote', quote);
      if (latestPgName != null && latestPgName.isNotEmpty) {
        await HomeWidget.saveWidgetData<String>('latest_pg', latestPgName);
      }
      await HomeWidget.updateWidget(
        androidName: _androidWidgetName,
      );
    } catch (_) {}
  }
}
