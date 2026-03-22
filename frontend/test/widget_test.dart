import 'package:flutter_test/flutter_test.dart';

import 'package:frontend/main.dart';

void main() {
  testWidgets('workbench renders key sections', (WidgetTester tester) async {
    await tester.pumpWidget(const ManusWorkbenchApp());
    await tester.pump();

    expect(find.text('MANUS WORKBENCH'), findsOneWidget);
    expect(find.text('Task Composer'), findsOneWidget);
    expect(find.text('Role Model Routing'), findsOneWidget);
  });
}
