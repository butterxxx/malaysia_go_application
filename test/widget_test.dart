import 'package:flutter_test/flutter_test.dart';
import 'package:malaysia_go_application/main.dart';

void main() {
  testWidgets('Welcome page displays correctly', (WidgetTester tester) async {
    await tester.pumpWidget(const MalaysiaGoApp());
    await tester.pumpAndSettle();

    expect(
      find.text('Explore  ·  Discover  ·  Experience'),
      findsOneWidget,
    );

    expect(
      find.text('Malaysia Like Never Before!'),
      findsOneWidget,
    );

    expect(
      find.text('Get Started'),
      findsOneWidget,
    );

    expect(
      find.text('Login / Sign Up'),
      findsOneWidget,
    );
  });
}