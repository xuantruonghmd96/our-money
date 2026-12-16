import 'package:flutter_test/flutter_test.dart';
import 'package:our_money/main.dart' as app;

void main() {
  testWidgets('the entry point mounts the root widget', (tester) async {
    app.main();
    await tester.pump();

    expect(find.byType(app.OurMoneyApp), findsOneWidget);
  });
}
