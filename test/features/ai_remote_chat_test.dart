import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nutrivision_capstone_project/core/storage/local_key_value_store.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/data/datasources/ai_chat_remote_data_source.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/data/models/ai_chat_request.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/data/repositories/in_memory_ai_assistant_repository.dart';
import 'package:nutrivision_capstone_project/features/auth/data/repositories/in_memory_auth_repository.dart';
import 'package:nutrivision_capstone_project/features/auth/domain/repositories/auth_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/data/repositories/in_memory_onboarding_repository.dart';
import 'package:nutrivision_capstone_project/features/onboarding/domain/entities/onboarding_profile.dart';
import 'package:nutrivision_capstone_project/features/profile/data/repositories/in_memory_profile_repository.dart';
import 'package:nutrivision_capstone_project/features/profile/domain/entities/profile_settings.dart';
import 'package:nutrivision_capstone_project/features/ai_assistant/domain/entities/ai_chat_message.dart';
import 'package:nutrivision_capstone_project/features/recommendations/data/repositories/in_memory_recommendations_repository.dart';
import 'package:nutrivision_capstone_project/features/recommendations/domain/entities/recipe.dart';

/// The assistant answers through the AI proxy (Gemini) when it is signed in
/// and the proxy answers; otherwise it uses its local reply. See
/// docs/ai-assistant-architecture.md.
void main() {
  late InMemoryAuthRepository auth;
  late InMemoryKeyValueStore store;
  late InMemoryOnboardingRepository onboarding;
  late InMemoryProfileRepository profile;
  late InMemoryRecommendationsRepository recipes;
  late _FakeAiRemote remote;
  late InMemoryAiAssistantRepository ai;

  Future<void> signIn(String email) async {
    await auth.signIn(email: email, password: 'Password1');
    await _settle();
  }

  setUp(() async {
    auth = InMemoryAuthRepository();
    store = InMemoryKeyValueStore();
    onboarding = InMemoryOnboardingRepository(
      store: store,
      authRepository: auth,
    );
    profile = InMemoryProfileRepository(store: store, authRepository: auth);
    recipes = InMemoryRecommendationsRepository(
      store: store,
      authRepository: auth,
    );
    remote = _FakeAiRemote();
    ai = InMemoryAiAssistantRepository(
      store: store,
      authRepository: auth,
      onboardingRepository: onboarding,
      recommendationsRepository: recipes,
      profileRepository: profile,
      remote: remote,
    );
    await signIn('maya@test.com');
    // The user allowed the assistant to use their data (off by default).
    await profile.saveSettings(const ProfileSettings(allowAiContext: true));
    await onboarding.initialize();
    await onboarding.saveDraft(
      const OnboardingProfile(
        goal: 'Lose weight',
        dietaryPreferences: {'Vegetarian'},
        allergies: {'Peanuts'},
      ),
    );
  });

  tearDown(() => ai.dispose());

  test('a valid remote reply replaces the local one', () async {
    remote.next = const AiRemoteReply(text: 'Gemini says hi.');

    final reply = await ai.sendMessage('How am I doing?');

    expect(reply.text, 'Gemini says hi.');
    expect(remote.requests, hasLength(1));
    expect((await ai.getHistory()).map((m) => m.text), [
      'How am I doing?',
      'Gemini says hi.',
    ]);
  });

  test(
    'the request carries the question, history, and minimal context',
    () async {
      remote.next = const AiRemoteReply(text: 'One.');
      await ai.sendMessage('First question');
      remote.next = const AiRemoteReply(text: 'Two.');
      await ai.sendMessage('Second question');

      final request = remote.requests.last;
      expect(request.message, 'Second question');
      expect(request.history.map((t) => t.text), ['First question', 'One.']);
      final context = request.context!;
      expect(context.goal, 'Lose weight');
      expect(context.allergies, ['Peanuts']);
      expect(context.dietaryPreferences, ['Vegetarian']);
      expect(
        context.targets.keys,
        containsAll(['calories', 'proteinGrams', 'waterMl']),
      );
      expect(
        context.today.keys,
        containsAll(['consumedKcal', 'remainingKcal', 'waterMl']),
      );
      // Carbs and fat too, so the AI can close a protein gap without going
      // over them (owner request, 2026-12-03).
      expect(
        context.today.keys,
        containsAll([
          'consumedCarbs',
          'remainingCarbs',
          'consumedFat',
          'remainingFat',
        ]),
      );

      final sent = jsonEncode(request.toJson());
      expect(sent, isNot(contains('maya@test.com')));
      expect(sent, isNot(contains(auth.currentScopeId)));
    },
  );

  test('candidate recipes are the safe ones, with no personal data', () async {
    remote.next = const AiRemoteReply(text: 'Ok.');
    await ai.sendMessage('Dinner idea?');

    final candidates = remote.requests.single.candidates;
    final safe = await recipes.getRecommendedRecipes();
    expect(candidates, isNotEmpty);
    expect(candidates.length, lessThanOrEqualTo(8));
    expect(
      candidates.map((c) => c.id),
      everyElement(isIn(safe.map((r) => r.id))),
    );
  });

  test('with "AI context" off only the question and chat are sent', () async {
    await profile.saveSettings(const ProfileSettings(allowAiContext: false));
    remote.next = const AiRemoteReply(text: 'General answer.');

    await ai.sendMessage('What is protein?');

    final request = remote.requests.single;
    expect(request.context, isNull);
    expect(request.candidates, isEmpty);
    expect(jsonEncode(request.toJson()), isNot(contains('Peanuts')));
  });

  test('a recipe id outside the candidates is dropped', () async {
    remote.next = const AiRemoteReply(
      text: 'Try it.',
      recipeIds: ['not-a-recipe'],
    );

    final reply = await ai.sendMessage('Dinner idea?');

    expect(reply.text, 'Try it.');
    expect(reply.suggestedRecipeIds, isEmpty);
    expect(reply.source, AiReplySource.ai);
  });

  test(
    'a recipe named in the reply becomes a card; one not named does not',
    () async {
      final offered = await recipes.getRecommendedRecipes();
      final first = offered[0];
      final second = offered[1];
      remote.next = AiRemoteReply(
        text: 'Try "${first.title}" tonight.',
        recipeIds: [first.id, second.id],
      );

      final reply = await ai.sendMessage('Dinner idea?');

      // The second id was offered but its title is not in the text.
      expect(reply.suggestedRecipeIds, [first.id]);
    },
  );

  test(
    'several recipes named in the reply give several cards, at most three',
    () async {
      final offered = (await recipes.getRecommendedRecipes()).take(4).toList();
      remote.next = AiRemoteReply(
        text: 'Ideas: ${offered.map((r) => r.title).join(', ')}.',
        recipeIds: [for (final r in offered) r.id],
      );

      final reply = await ai.sendMessage('Give me four ideas');

      expect(reply.suggestedRecipeIds, [for (final r in offered.take(3)) r.id]);
    },
  );

  test('a title written with "and" instead of "&" still matches', () async {
    final custom = InMemoryRecommendationsRepository(
      initialRecipes: [_recipe('r1', 'Chicken & quinoa bowl')],
    );
    final local = InMemoryAiAssistantRepository(
      store: store,
      authRepository: auth,
      onboardingRepository: onboarding,
      recommendationsRepository: custom,
      profileRepository: profile,
      remote: remote,
    );
    addTearDown(local.dispose);
    remote.next = const AiRemoteReply(
      text: 'Have the chicken and quinoa bowl.',
      recipeIds: ['r1'],
    );

    final reply = await local.sendMessage('Dinner?');

    expect(reply.suggestedRecipeIds, ['r1']);
  });

  test(
    'a reply that mentions an allergen gets a warning and no cards',
    () async {
      final offered = await recipes.getRecommendedRecipes();
      remote.next = AiRemoteReply(
        text: 'Try ${offered.first.title} with peanut sauce.',
        recipeIds: [offered.first.id],
      );

      final reply = await ai.sendMessage('Dinner idea?');

      expect(reply.suggestedRecipeIds, isEmpty);
      expect(reply.text, contains('Peanuts'));
      expect(reply.text, contains('allergy list'));
    },
  );

  test(
    '"peanut-free" and "without peanuts" do not trigger the warning',
    () async {
      remote.next = const AiRemoteReply(
        text: 'A peanut-free snack, made without peanuts, is fine.',
      );

      final reply = await ai.sendMessage('Snack?');

      expect(reply.text, isNot(contains('allergy list')));
    },
  );

  test(
    'the candidates follow the question and the request carries the hour',
    () async {
      final custom = InMemoryRecommendationsRepository(
        initialRecipes: [
          _recipe('beef', 'Beef stew', mealTypes: {'Dinner'}),
          _recipe('salmon', 'Lemon salmon', mealTypes: {'Dinner'}),
          _recipe('oats', 'Berry oats', mealTypes: {'Breakfast'}),
        ],
      );
      final local = InMemoryAiAssistantRepository(
        store: store,
        authRepository: auth,
        onboardingRepository: onboarding,
        recommendationsRepository: custom,
        profileRepository: profile,
        remote: remote,
      );
      addTearDown(local.dispose);
      remote.next = const AiRemoteReply(text: 'Ok.');

      await local.sendMessage('I want something with salmon for dinner');

      final request = remote.requests.last;
      expect(request.candidates.first.id, 'salmon');
      expect(request.candidates.first.mealTypes, ['dinner']);
      expect(request.context!.localTime, matches(RegExp(r'^\d{2}:\d{2}$')));
      expect(
        request.context!.mealSlot,
        isIn(['Breakfast', 'Lunch', 'Dinner', 'Late night']),
      );
    },
  );

  test(
    'replies of the built-in assistant are not sent back as history',
    () async {
      remote.error = const AiChatUnavailableException('status_429');
      await ai.sendMessage('First question');
      remote.error = null;
      remote.next = const AiRemoteReply(text: 'AI answer.');
      await ai.sendMessage('Second question');
      await ai.sendMessage('Third question');

      final history = remote.requests.last.history.map((t) => t.text).toList();
      expect(history, ['Second question', 'AI answer.']);
      expect(history.any((t) => t.contains('kcal')), isFalse);
    },
  );

  test('an unavailable proxy falls back to the local reply', () async {
    remote.error = const AiChatUnavailableException('status_429');

    final reply = await ai.sendMessage('How am I doing?');

    expect(reply.text, contains('kcal'));
    expect(remote.requests, hasLength(1));
  });

  test('an empty or oversized reply falls back to the local one', () async {
    remote.next = const AiRemoteReply(text: '   ');
    expect((await ai.sendMessage('One')).text, contains('kcal'));

    remote.next = AiRemoteReply(text: 'a' * 5000);
    expect((await ai.sendMessage('Two')).text, contains('kcal'));
  });

  test('a proxy that never answers falls back after the timeout', () async {
    final slow = InMemoryAiAssistantRepository(
      store: store,
      authRepository: auth,
      onboardingRepository: onboarding,
      profileRepository: profile,
      remote: _HangingAiRemote(),
      remoteTimeout: const Duration(milliseconds: 50),
    );
    addTearDown(slow.dispose);

    final reply = await slow.sendMessage('How am I doing?');

    expect(reply.text, contains('kcal'));
  });

  test('signed out, the proxy is not called', () async {
    await auth.signOut();
    await _settle();
    remote.next = const AiRemoteReply(text: 'Should not be used.');

    final reply = await ai.sendMessage('How am I doing?');

    expect(remote.requests, isEmpty);
    expect(reply.text, contains('kcal'));
  });

  test('an account switch while the proxy answers keeps the question for the '
      'first account only', () async {
    final gate = Completer<void>();
    remote
      ..next = const AiRemoteReply(text: 'Late reply.')
      ..gate = gate;

    final send = ai.sendMessage('What should I eat?');
    await _settle();
    await signIn('other@test.com');
    gate.complete();

    await expectLater(send, throwsA(isA<StateError>()));
    expect(await ai.getHistory(), isEmpty, reason: "the other account's chat");
    final stored =
        jsonDecode((await store.getString('ai_chat_v1_maya@test.com'))!)
            as List<dynamic>;
    expect(stored.map((m) => (m as Map)['text']), ['What should I eat?']);
  });

  test('without a proxy the local reply is unchanged', () async {
    final local = InMemoryAiAssistantRepository(
      store: store,
      authRepository: auth,
      onboardingRepository: onboarding,
    );
    addTearDown(local.dispose);

    final reply = await local.sendMessage('How am I doing?');

    expect(reply.text, contains('kcal'));
  });

  test('the auth contract provides the token the proxy needs', () async {
    expect(auth, isA<AuthRepository>());
    expect(await auth.getIdToken(), isNull);
  });
}

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _FakeAiRemote implements AiChatRemoteDataSource {
  final List<AiChatRequest> requests = [];
  AiRemoteReply? next;
  AiChatUnavailableException? error;
  Completer<void>? gate;

  @override
  Future<AiRemoteReply> ask(AiChatRequest request) async {
    requests.add(request);
    final wait = gate;
    if (wait != null) await wait.future;
    final failure = error;
    if (failure != null) throw failure;
    return next!;
  }
}

class _HangingAiRemote implements AiChatRemoteDataSource {
  @override
  Future<AiRemoteReply> ask(AiChatRequest request) =>
      Completer<AiRemoteReply>().future;
}

Recipe _recipe(
  String id,
  String title, {
  Set<String> mealTypes = const {'Dinner'},
}) => Recipe(
  id: id,
  title: title,
  description: '',
  totalTime: '',
  difficulty: '',
  proteinPerServing: '30 g protein',
  calories: 500,
  protein: '30 g',
  carbs: '40 g',
  fat: '15 g',
  imageUrl: '',
  ingredients: const [],
  steps: const [],
  prepTime: '',
  cookTime: '',
  mealTypes: mealTypes,
);
