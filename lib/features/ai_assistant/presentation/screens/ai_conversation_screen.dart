import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';
import '../../../../core/widgets/app_overlay_scaffold.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../onboarding/presentation/bloc/onboarding_bloc.dart';
import '../../../recommendations/domain/entities/recipe.dart';
import '../../../recommendations/presentation/bloc/recommendations_bloc.dart';
import '../../domain/entities/ai_chat_message.dart';
import '../bloc/ai_assistant_bloc.dart';

/// NutriVision AI Conversation screen (Figma node 185:5676).
class AiConversationScreen extends StatefulWidget {
  const AiConversationScreen({super.key});

  @override
  State<AiConversationScreen> createState() => _AiConversationScreenState();
}

class _AiConversationScreenState extends State<AiConversationScreen> {
  static const _starterPrompts = [
    "What's for dinner?",
    'Hit my protein goal',
    'Check my hydration',
    'Meal ideas with salmon',
  ];

  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<AiAssistantBloc>().add(const AiAssistantStarted());
    });
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendPrompt(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _inputController.clear();
    context.read<AiAssistantBloc>().add(AiMessageSubmitted(trimmed));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 180,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  String _profileBadge(BuildContext context) {
    try {
      final profile = BlocProvider.of<OnboardingBloc>(
        context,
        listen: true,
      ).state.profile;
      final parts = <String>[];
      final diets = profile.dietaryPreferences
          .where((d) => d != 'No preference')
          .toList();
      if (diets.isNotEmpty) {
        parts.add(diets.join(', '));
      } else {
        parts.add('Balanced');
      }
      final allergies = profile.activeAllergies;
      if (allergies.isEmpty) {
        parts.add('No declared allergies');
      } else {
        parts.addAll(allergies.map((a) => 'No $a'));
      }
      return parts.join(' · ');
    } catch (_) {
      return 'Personalized · Allergy-aware guidance';
    }
  }

  Recipe? _findRecipe(BuildContext context, String? recipeId) {
    if (recipeId == null || recipeId.isEmpty) return null;
    try {
      final recipes = BlocProvider.of<RecommendationsBloc>(
        context,
        listen: true,
      ).state.recipes;
      for (final r in recipes) {
        if (r.id == recipeId) return r;
      }
    } catch (_) {}
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final badgeText = _profileBadge(context);
    final headerHeight = AppOverlayScaffold.contentTop(
      context,
      AppResponsive.standardHeaderHeight,
    );

    return BlocConsumer<AiAssistantBloc, AiAssistantState>(
      listener: (context, state) {
        if (state.errorMessage != null) {
          AppToast.show(
            context,
            message: state.errorMessage!,
            type: AppToastType.error,
          );
        }
      },
      builder: (context, state) {
        return AppOverlayScaffold(
          header: _AssistantHeader(
            onBack: () => context.pop(),
            showClear: state.messages.isNotEmpty,
            onClear: () {
              context.read<AiAssistantBloc>().add(const AiHistoryCleared());
              AppToast.show(
                context,
                message: 'Conversation cleared.',
                type: AppToastType.info,
              );
            },
          ),
          body: Column(
            children: [
              Expanded(
                child: ListView(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    AppResponsive.value(context, 20),
                    headerHeight + AppResponsive.value(context, 16),
                    AppResponsive.value(context, 20),
                    AppResponsive.value(context, 16),
                  ),
                  children: [
                    // Intro card + profile badge
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(AppResponsive.value(context, 16)),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: const Color(0xFFDCE4D2)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.auto_awesome_rounded,
                                size: 16,
                                color: AppColors.green,
                              ),
                              SizedBox(width: AppResponsive.value(context, 6)),
                              Text(
                                'NUTRIVISION AI',
                                style: TextStyle(
                                  color: AppColors.green,
                                  fontSize: AppResponsive.font(context, 11),
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: AppResponsive.value(context, 8)),
                          Text(
                            "Hi! I'm your NutriVision AI. I can suggest meals, check remaining calories & protein, and track hydration — guided by your saved preferences and allergies.",
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: AppResponsive.font(context, 13.5),
                              height: 1.45,
                            ),
                          ),
                          SizedBox(height: AppResponsive.value(context, 10)),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: AppResponsive.value(context, 10),
                              vertical: AppResponsive.value(context, 5),
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.softGreen.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.verified_user_rounded,
                                  size: 13,
                                  color: AppColors.green,
                                ),
                                SizedBox(
                                  width: AppResponsive.value(context, 5),
                                ),
                                Flexible(
                                  child: Text(
                                    badgeText,
                                    style: TextStyle(
                                      color: AppColors.darkGreen,
                                      fontSize: AppResponsive.font(context, 11),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(context, 14)),

                    // Starter prompt chips
                    Text(
                      'TRY ASKING',
                      style: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(context, 11),
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(context, 8)),
                    Wrap(
                      spacing: AppResponsive.value(context, 8),
                      runSpacing: AppResponsive.value(context, 8),
                      children: _starterPrompts.map((prompt) {
                        return ActionChip(
                          label: Text(prompt),
                          backgroundColor: const Color(0xFFEDF0E1),
                          side: const BorderSide(color: Color(0xFFDCE4D2)),
                          labelStyle: TextStyle(
                            color: AppColors.darkGreen,
                            fontSize: AppResponsive.font(context, 12),
                            fontWeight: FontWeight.w700,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(100),
                          ),
                          onPressed: state.isSending
                              ? null
                              : () => _sendPrompt(prompt),
                        );
                      }).toList(),
                    ),
                    SizedBox(height: AppResponsive.value(context, 18)),

                    if (state.status == AiAssistantStatus.loading &&
                        state.messages.isEmpty)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(
                            color: AppColors.green,
                          ),
                        ),
                      )
                    else if (state.messages.isNotEmpty) ...[
                      Center(
                        child: Padding(
                          padding: EdgeInsets.only(
                            bottom: AppResponsive.value(context, 12),
                          ),
                          child: Text(
                            DateFormat(
                              'EEE, MMM d · h:mm a',
                            ).format(state.messages.first.timestamp),
                            style: TextStyle(
                              color: AppColors.mutedGreen,
                              fontSize: AppResponsive.font(context, 11),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      ...state.messages.map((msg) {
                        final isUser = msg.sender == AiChatSender.user;
                        final suggested = isUser
                            ? null
                            : _findRecipe(context, msg.suggestedRecipeId);
                        return _MessageBubble(
                          message: msg,
                          suggestedRecipe: suggested,
                          onViewRecipe: suggested == null
                              ? null
                              : () {
                                  context.read<RecommendationsBloc>().add(
                                    RecipeDetailsRequested(suggested.id),
                                  );
                                  context.pushNamed(
                                    'recipe-details',
                                    queryParameters: {'id': suggested.id},
                                  );
                                },
                        );
                      }),
                    ],

                    if (state.isSending)
                      Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: AppResponsive.value(context, 8),
                        ),
                        child: Row(
                          children: [
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.green,
                              ),
                            ),
                            SizedBox(width: AppResponsive.value(context, 8)),
                            Text(
                              'Thinking with your nutrition context...',
                              style: TextStyle(
                                color: AppColors.mutedGreen,
                                fontSize: AppResponsive.font(context, 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),

              // Message composer docked cleanly
              SafeArea(
                top: false,
                child: Container(
                  padding: EdgeInsets.fromLTRB(
                    AppResponsive.value(context, 16),
                    AppResponsive.value(context, 10),
                    AppResponsive.value(context, 16),
                    AppResponsive.value(context, 12),
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.cream,
                    border: Border(
                      top: BorderSide(
                        color: const Color(0xFFDCE4D2).withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppResponsive.value(context, 14),
                          vertical: AppResponsive.value(context, 4),
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(100),
                          border: Border.all(color: const Color(0xFFDCE4D2)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _inputController,
                                textInputAction: TextInputAction.send,
                                onSubmitted: (_) =>
                                    _sendPrompt(_inputController.text),
                                style: TextStyle(
                                  color: AppColors.darkGreen,
                                  fontSize: AppResponsive.font(context, 13.5),
                                ),
                                decoration: const InputDecoration(
                                  hintText:
                                      'Ask about meals, macros or hydration...',
                                  hintStyle: TextStyle(
                                    color: AppColors.mutedGreen,
                                  ),
                                  border: InputBorder.none,
                                  isDense: true,
                                ),
                              ),
                            ),
                            SizedBox(width: AppResponsive.value(context, 8)),
                            InkWell(
                              onTap: state.isSending
                                  ? null
                                  : () => _sendPrompt(_inputController.text),
                              borderRadius: BorderRadius.circular(100),
                              child: Container(
                                width: AppResponsive.value(context, 38),
                                height: AppResponsive.value(context, 38),
                                decoration: const BoxDecoration(
                                  color: AppColors.green,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.arrow_upward_rounded,
                                  color: AppColors.lime,
                                  size: 20,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: AppResponsive.value(context, 5)),
                      Text(
                        'Guidance is informational and respects your saved allergies.',
                        style: TextStyle(
                          color: AppColors.mutedGreen,
                          fontSize: AppResponsive.font(context, 10.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AssistantHeader extends StatelessWidget {
  const _AssistantHeader({
    required this.onBack,
    required this.showClear,
    required this.onClear,
  });

  final VoidCallback onBack;
  final bool showClear;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;
    return Container(
      width: double.infinity,
      height:
          topPadding +
          AppResponsive.value(context, AppResponsive.standardHeaderHeight),
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(AppResponsive.value(context, 38)),
          bottomRight: Radius.circular(AppResponsive.value(context, 38)),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        AppResponsive.value(context, 16),
        topPadding + AppResponsive.value(context, 8),
        AppResponsive.value(context, 16),
        AppResponsive.value(context, 10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              InkWell(
                onTap: onBack,
                borderRadius: BorderRadius.circular(100),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    SizedBox(width: AppResponsive.value(context, 4)),
                    Text(
                      'Discover',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: AppResponsive.font(context, 13),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  if (showClear)
                    TextButton.icon(
                      onPressed: onClear,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppResponsive.value(context, 8),
                          vertical: AppResponsive.value(context, 2),
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(
                        Icons.refresh_rounded,
                        size: 16,
                        color: AppColors.lime,
                      ),
                      label: Text(
                        'New chat',
                        style: TextStyle(
                          color: AppColors.lime,
                          fontSize: AppResponsive.font(context, 12),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else
                    Text(
                      'NutriVision',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: AppResponsive.font(context, 13),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                ],
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 6)),
          Center(
            child: Text(
              'AI Nutrition Assistant',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: AppResponsive.font(context, 20),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          SizedBox(height: AppResponsive.value(context, 2)),
          Center(
            child: Text(
              'Tailored meal suggestions & live macro answers.',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.softGreen,
                fontSize: AppResponsive.font(context, 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    this.suggestedRecipe,
    this.onViewRecipe,
  });

  final AiChatMessage message;
  final Recipe? suggestedRecipe;
  final VoidCallback? onViewRecipe;

  @override
  Widget build(BuildContext context) {
    final isUser = message.sender == AiChatSender.user;
    if (isUser) {
      return Padding(
        padding: EdgeInsets.only(bottom: AppResponsive.value(context, 12)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Flexible(
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.sizeOf(context).width * 0.78,
                ),
                padding: EdgeInsets.all(AppResponsive.value(context, 14)),
                decoration: const BoxDecoration(
                  color: AppColors.green,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(18),
                    topRight: Radius.circular(18),
                    bottomLeft: Radius.circular(18),
                    bottomRight: Radius.circular(4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      message.text,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: AppResponsive.font(context, 13.5),
                        height: 1.4,
                      ),
                    ),
                    SizedBox(height: AppResponsive.value(context, 4)),
                    Text(
                      DateFormat('h:mm a').format(message.timestamp),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: AppResponsive.font(context, 10),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: AppResponsive.value(context, 16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.chat_bubble_outline_rounded,
                size: 14,
                color: AppColors.green,
              ),
              SizedBox(width: AppResponsive.value(context, 5)),
              Text(
                'NUTRIVISION AI',
                style: TextStyle(
                  color: AppColors.green,
                  fontSize: AppResponsive.font(context, 10.5),
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
            ],
          ),
          SizedBox(height: AppResponsive.value(context, 6)),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(AppResponsive.value(context, 14)),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(18),
              ),
              border: Border.all(color: const Color(0xFFDCE4D2)),
            ),
            child: Text(
              message.text,
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 13.5),
                height: 1.45,
              ),
            ),
          ),
          if (suggestedRecipe != null) ...[
            SizedBox(height: AppResponsive.value(context, 8)),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(AppResponsive.value(context, 14)),
              decoration: BoxDecoration(
                color: const Color(0xFFEDF0E1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.network(
                          suggestedRecipe!.imageUrl,
                          width: AppResponsive.value(context, 66),
                          height: AppResponsive.value(context, 66),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            width: AppResponsive.value(context, 66),
                            height: AppResponsive.value(context, 66),
                            color: AppColors.softGreen,
                            child: const Icon(
                              Icons.restaurant_rounded,
                              color: AppColors.green,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: AppResponsive.value(context, 12)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Suggested recipe',
                              style: TextStyle(
                                color: AppColors.green,
                                fontSize: AppResponsive.font(context, 11),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: AppResponsive.value(context, 2)),
                            Text(
                              suggestedRecipe!.title,
                              style: TextStyle(
                                color: AppColors.darkGreen,
                                fontSize: AppResponsive.font(context, 15),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: AppResponsive.value(context, 4)),
                            Text(
                              '${suggestedRecipe!.calories} kcal · P ${suggestedRecipe!.protein} · C ${suggestedRecipe!.carbs} · F ${suggestedRecipe!.fat}',
                              style: TextStyle(
                                color: AppColors.mutedGreen,
                                fontSize: AppResponsive.font(context, 11.5),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: AppResponsive.value(context, 10)),
                  Text(
                    suggestedRecipe!.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppColors.darkGreen.withValues(alpha: 0.8),
                      fontSize: AppResponsive.font(context, 12),
                      height: 1.35,
                    ),
                  ),
                  SizedBox(height: AppResponsive.value(context, 10)),
                  SizedBox(
                    width: double.infinity,
                    height: AppResponsive.value(context, 42),
                    child: OutlinedButton.icon(
                      onPressed: onViewRecipe,
                      icon: const Icon(Icons.arrow_outward_rounded, size: 16),
                      label: Text(
                        'View recipe',
                        style: TextStyle(
                          fontSize: AppResponsive.font(context, 13),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.green,
                        side: const BorderSide(color: AppColors.green),
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
