import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:performance_monitor_example/main.dart';
import 'package:performance_monitor/performance_monitor.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('Home screen renders action buttons', (WidgetTester tester) async {
    final monitor = PerformanceMonitor.instance;
    if (!monitor.isInitialized) {
      await monitor.init();
    }

    await tester.pumpWidget(MyApp(monitor: monitor));
    await tester.pump();

    expect(find.text('Performance Monitor Demo'), findsWidgets);
    expect(find.text('Make a successful API call'), findsOneWidget);
    expect(find.text('Open performance dashboard'), findsOneWidget);
  });
}
