import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/core/theme/app_theme.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/data/repositories/in_memory_ai_assistant_repository.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/usecases/clear_ai_chat_history.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/usecases/get_ai_chat_history.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/usecases/send_ai_message.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/presentation/bloc/ai_assistant_bloc.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/presentation/screens/ai_conversation_screen.dart';
import 'package:nutrivision_capstone_project/features/profile/data/repositories/in_memory_profile_repository.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/entities/profile_settings.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/clear_user_data.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/export_user_data.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/get_profile_settings.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/usecases/save_profile_settings.dart';
import 'package:nutrivision_capstone_project/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:nutrivision_capstone_project/features/profile/data/models/settings_preferences_section.dart';

/// The assistant uses the user's data when the setting is on. Owner decision,
/// 2026-12-04: it is on for new accounts; settings saved before without it
/// keep it off. When off, the chat explains this with a button to turn it on.
void main() {
  test('the setting is on for new accounts, off when missing from stored '
      'data', () {
    expect(const ProfileSettings().allowAiContext, isTrue);
    expect(ProfileSettings.fromJson(const {}).allowAiContext, isFalse);
    expect(
      ProfileSettings.fromJson(const {'allowAiContext': true}).allowAiContext,
      isTrue,
    );
  });

  test('a new account with no settings in Firestore starts with it on', () {
    final fresh = SettingsPreferencesSection.fromFirestore(
      null,
      pushPermissionStatus: 'notChecked',
    );
    expect(fresh.allowAiContext, isTrue);
    final older = SettingsPreferencesSection.fromFirestore(const {
      'mealReminders': true,
    }, pushPermissionStatus: 'notChecked');
    expect(older.allowAiContext, isFalse);
  });

  Future<(InMemoryProfileRepository, ProfileBloc)> open(
    WidgetTester tester, {
    bool allowed = false,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final profile = InMemoryProfileRepository(store: InMemoryKeyValueStore());
    await tester.runAsync(
      () => profile.saveSettings(ProfileSettings(allowAiContext: allowed)),
    );
    final profileBloc = ProfileBloc(
      getSettings: GetProfileSettings(profile),
      saveSettings: SaveProfileSettings(profile),
      exportUserData: ExportUserData(profile),
      clearUserData: ClearUserData(profile),
      repository: profile,
    );
    final ai = InMemoryAiAssistantRepository();
    final aiBloc = AiAssistantBloc(
      getHistory: GetAiChatHistory(ai),
      sendMessage: SendAiMessage(ai),
      clearHistory: ClearAiChatHistory(ai),
      repository: ai,
    );
    addTearDown(() async {
      await profileBloc.close();
      await aiBloc.close();
      ai.dispose();
    });
    await tester.runAsync(() async {
      profileBloc.add(const ProfileStarted());
      aiBloc.add(const AiAssistantStarted());
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: aiBloc),
          BlocProvider.value(value: profileBloc),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const AiConversationScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    return (profile, profileBloc);
  }

  testWidgets('the banner explains that personalized answers are off', (
    tester,
  ) async {
    await open(tester);

    expect(find.text('Personalized answers are off'), findsOneWidget);
    expect(
      find.textContaining('your name and email never are'),
      findsOneWidget,
    );
    expect(find.text('Turn on personalized answers'), findsOneWidget);
  });

  testWidgets('turning it on saves the setting and hides the banner', (
    tester,
  ) async {
    final (profile, _) = await open(tester);

    await tester.ensureVisible(find.text('Turn on personalized answers'));
    await tester.pump();
    await tester.tap(find.text('Turn on personalized answers'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 400));

    final saved = await tester.runAsync(profile.getSettings);
    expect(saved!.allowAiContext, isTrue);
    expect(find.text('Personalized answers are off'), findsNothing);
  });

  testWidgets('no banner once the user allowed it', (tester) async {
    await open(tester, allowed: true);

    expect(find.text('Personalized answers are off'), findsNothing);
  });
}
