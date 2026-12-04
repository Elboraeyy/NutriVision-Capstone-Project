import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/data/repositories/in_memory_ai_assistant_repository.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/presentation/widgets/ai_conversation_widgets.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/repositories/in_memory_onboarding_repository.dart';

/// Chat messages follow the language they are written in (Arabic reads right
/// to left), AI replies show their light formatting instead of raw marks, and
/// the local reply is honest about questions it cannot read.
void main() {
  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
  }

  TextDirection directionOf(WidgetTester tester, Finder text) =>
      Directionality.of(tester.element(text));

  Finder rich(String text) => find.textContaining(text, findRichText: true);

  group('text direction', () {
    testWidgets('an Arabic message reads right to left', (tester) async {
      await pump(
        tester,
        const AiUserBubble(text: 'انا جعانة ومش عارفة اكل ايه'),
      );

      expect(directionOf(tester, rich('انا جعانة')), TextDirection.rtl);
    });

    testWidgets('an English message reads left to right', (tester) async {
      await pump(tester, const AiUserBubble(text: "I'm hungry at 3am"));

      expect(directionOf(tester, rich("I'm hungry")), TextDirection.ltr);
    });

    testWidgets('an Arabic AI reply reads right to left', (tester) async {
      await pump(tester, const AiAssistantBubble(text: 'جرّبي سلطة الدجاج'));

      expect(directionOf(tester, rich('سلطة')), TextDirection.rtl);
    });

    testWidgets('the composer follows the language being typed', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await pump(tester, AiComposer(controller: controller, onSend: (_) {}));

      await tester.enterText(find.byType(TextField), 'اكل ايه');
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byType(TextField)).textDirection,
        TextDirection.rtl,
      );

      await tester.enterText(find.byType(TextField), 'what to eat');
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byType(TextField)).textDirection,
        TextDirection.ltr,
      );
    });
  });

  group('AI reply formatting', () {
    testWidgets('bold marks and bullets are shown, not the raw symbols', (
      tester,
    ) async {
      await pump(
        tester,
        const AiAssistantBubble(
          text:
              'Try **oats with berries** tonight.\n'
              '* High in fiber\n'
              '- Low in sugar\n'
              '## Tip\n'
              'Drink water.',
        ),
      );

      final all = tester
          .widgetList<RichText>(find.byType(RichText))
          .map((w) => w.text.toPlainText())
          .join('\n');
      expect(all, contains('Try oats with berries tonight.'));
      expect(all, contains('High in fiber'));
      expect(all, contains('Tip'));
      expect(all, isNot(contains('**')));
      expect(all, isNot(contains('## ')));
      expect(all, isNot(contains('* High')));
      expect(find.text('•  '), findsNWidgets(2));
    });

    testWidgets('the user\'s own message is shown exactly as typed', (
      tester,
    ) async {
      await pump(tester, const AiUserBubble(text: 'what is **this**? * a'));

      expect(rich('what is **this**? * a'), findsOneWidget);
    });
  });

  group('local reply', () {
    late InMemoryAiAssistantRepository ai;

    setUp(() async {
      final auth = InMemoryAuthRepository();
      final store = InMemoryKeyValueStore();
      await auth.signIn(email: 'maya@test.com', password: 'Password1');
      ai = InMemoryAiAssistantRepository(
        store: store,
        authRepository: auth,
        onboardingRepository: InMemoryOnboardingRepository(
          store: store,
          authRepository: auth,
        ),
      );
    });

    tearDown(() => ai.dispose());

    test('a question it cannot read says so and keeps the day total', () async {
      final reply = await ai.sendMessage('انا جعانة ومش عارفة اكل ايه');

      expect(reply.text, contains("can't answer that right now"));
      expect(reply.text, contains('kcal'));
      expect(reply.text, isNot(contains('remaining for your')));
    });

    test('a question about the day still gets the day summary', () async {
      final reply = await ai.sendMessage('How many calories are left?');

      expect(reply.text, contains('remaining for your'));
    });
  });
}
