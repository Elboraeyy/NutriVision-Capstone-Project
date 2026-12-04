import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show Bidi;

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_responsive.dart';

// AI Conversation sections, matching the Figma "AI Conversation" frame
// (206:6461) at the 390 reference width. See
// docs/figma/ai_assistant/ai-conversation/design-notes.md.

/// Caps label such as "NUTRIVISION AI", "YOU" or "TRY ASKING".
class AiCapsLabel extends StatelessWidget {
  const AiCapsLabel(this.text, {super.key, this.color, this.icon});

  final String text;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final foreground = color ?? AppColors.darkGreen;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, color: foreground, size: AppResponsive.value(context, 19)),
          SizedBox(width: AppResponsive.value(context, 8)),
        ],
        Flexible(
          child: Text(
            text.toUpperCase(),
            style: TextStyle(
              color: foreground,
              fontSize: AppResponsive.font(context, 12),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

TextStyle _bubbleTextStyle(BuildContext context) => TextStyle(
  color: AppColors.darkGreen,
  fontSize: AppResponsive.font(context, 15),
  height: 1.4,
);

/// The reading direction of [text], from its first strong character (Arabic
/// reads right to left); null when it has none yet.
TextDirection? aiTextDirectionOf(String text) {
  if (text.trim().isEmpty) return null;
  return Bidi.detectRtlDirectionality(text)
      ? TextDirection.rtl
      : TextDirection.ltr;
}

/// A chat message with the direction of its language and, when [formatted],
/// the light formatting AI replies use: `**bold**`, `*`/`-` bullet lines, and
/// `#` headings shown as plain bold lines (the raw marks are not shown).
class AiMessageText extends StatelessWidget {
  const AiMessageText(
    this.text, {
    super.key,
    this.formatted = false,
    this.color,
  });

  final String text;
  final bool formatted;

  /// Text colour; dark green by default, cream in the user's green bubble.
  final Color? color;

  static final _bold = RegExp(r'\*\*(.+?)\*\*');
  static final _bullet = RegExp(r'^\s*(?:[*\-•])\s+(.*)$');
  static final _heading = RegExp(r'^\s*#{1,6}\s+(.*)$');

  List<InlineSpan> _inline(String line, TextStyle style) {
    final spans = <InlineSpan>[];
    var index = 0;
    for (final match in _bold.allMatches(line)) {
      if (match.start > index) {
        spans.add(TextSpan(text: line.substring(index, match.start)));
      }
      spans.add(
        TextSpan(
          text: match.group(1),
          style: style.copyWith(fontWeight: FontWeight.w800),
        ),
      );
      index = match.end;
    }
    if (index < line.length) spans.add(TextSpan(text: line.substring(index)));
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final base = _bubbleTextStyle(context);
    final style = color == null ? base : base.copyWith(color: color);
    final direction = aiTextDirectionOf(text) ?? Directionality.of(context);
    final lines = formatted ? text.trim().split('\n') : [text];
    double v(double base) => AppResponsive.value(context, base);

    final children = <Widget>[];
    for (final raw in lines) {
      if (formatted && raw.trim().isEmpty) {
        children.add(SizedBox(height: v(6)));
        continue;
      }
      final heading = formatted ? _heading.firstMatch(raw) : null;
      final bullet = formatted && heading == null
          ? _bullet.firstMatch(raw)
          : null;
      final content = heading?.group(1) ?? bullet?.group(1) ?? raw;
      final lineStyle = heading == null
          ? style
          : style.copyWith(fontWeight: FontWeight.w800);
      final spans = formatted
          ? _inline(content, lineStyle)
          : <InlineSpan>[TextSpan(text: content)];
      final line = Text.rich(
        TextSpan(style: lineStyle, children: spans),
        textAlign: TextAlign.start,
      );
      children.add(
        bullet == null
            ? line
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('•  ', style: style),
                  Expanded(child: line),
                ],
              ),
      );
    }

    return Directionality(
      textDirection: direction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

/// The assistant's light grey bubble on the left, like a messaging app
/// (owner request, 2026-12-03): the message and optional extra content (a
/// profile chip or a muted note).
class AiAssistantBubble extends StatelessWidget {
  const AiAssistantBubble({
    super.key,
    required this.text,
    this.note,
    this.footer,
  });

  final String text;

  /// Muted line under the message, e.g. the allergy reminder.
  final String? note;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      // Up to 88 % of the width; short replies stay short.
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .88,
        ),
        child: Semantics(
          container: true,
          label: 'NutriVision AI said',
          child: Container(
            padding: EdgeInsets.fromLTRB(v(16), v(14), v(16), v(14)),
            decoration: BoxDecoration(
              color: AppColors.chatGrey,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(v(24)),
                topRight: Radius.circular(v(24)),
                bottomRight: Radius.circular(v(24)),
                bottomLeft: Radius.circular(v(6)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AiMessageText(text, formatted: true),
                if (note != null) ...[
                  SizedBox(height: v(12)),
                  Text(
                    note!,
                    style: TextStyle(
                      color: AppColors.mutedGreen,
                      fontSize: AppResponsive.font(context, 13),
                      height: 1.4,
                    ),
                  ),
                ],
                if (footer != null) ...[SizedBox(height: v(12)), footer!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The user's green bubble on the right with light text, like a messaging
/// app (owner request, 2026-12-03).
class AiUserBubble extends StatelessWidget {
  const AiUserBubble({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Align(
      alignment: Alignment.centerRight,
      // The bubble hugs short messages, up to 78 % of the width.
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .78,
        ),
        child: Semantics(
          container: true,
          label: 'You said',
          child: Container(
            padding: EdgeInsets.fromLTRB(v(16), v(12), v(16), v(12)),
            decoration: BoxDecoration(
              color: AppColors.green,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(v(24)),
                topRight: Radius.circular(v(24)),
                bottomLeft: Radius.circular(v(24)),
                bottomRight: Radius.circular(v(6)),
              ),
            ),
            child: AiMessageText(text, color: AppColors.cream),
          ),
        ),
      ),
    );
  }
}

/// Shown while the user has not allowed the assistant to use their data:
/// explains what changes and what is sent, with a button to turn it on.
class AiContextBanner extends StatelessWidget {
  const AiContextBanner({super.key, required this.onTurnOn});

  final VoidCallback onTurnOn;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Semantics(
      container: true,
      label: 'Personalized answers are off',
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(v(16)),
        decoration: BoxDecoration(
          color: AppColors.softGreen,
          borderRadius: BorderRadius.circular(v(24)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Personalized answers are off',
              style: TextStyle(
                color: AppColors.darkGreen,
                fontSize: AppResponsive.font(context, 14),
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: v(6)),
            Text(
              'The assistant answers generally and cannot suggest recipes. '
              'Turn this on to let it use your daily targets, daily totals, '
              'diet and allergies. They are sent to the AI service with your '
              'question; your name and email never are. You can turn it off '
              'in Privacy & data.',
              style: TextStyle(
                color: AppColors.mutedGreen,
                fontSize: AppResponsive.font(context, 13),
                height: 1.4,
              ),
            ),
            SizedBox(height: v(10)),
            TextButton(
              onPressed: onTurnOn,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.darkGreen,
                minimumSize: Size(0, v(44)),
                padding: EdgeInsets.symmetric(horizontal: v(8)),
              ),
              child: Text(
                'Turn on personalized answers',
                style: TextStyle(
                  fontSize: AppResponsive.font(context, 14),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Soft green chip with a shield, e.g. "Flexitarian · No peanuts".
class AiProfileChip extends StatelessWidget {
  const AiProfileChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Semantics(
      label: 'Guided by: $label',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: v(12), vertical: v(6)),
        decoration: BoxDecoration(
          color: AppColors.softGreen,
          borderRadius: BorderRadius.circular(v(30)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.verified_user_outlined,
              color: AppColors.darkGreen,
              size: v(16),
            ),
            SizedBox(width: v(8)),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontSize: AppResponsive.font(context, 13),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "TRY ASKING" label and yellow prompt chips.
class AiPromptSuggestions extends StatelessWidget {
  const AiPromptSuggestions({
    super.key,
    required this.prompts,
    required this.onSelected,
  });

  final List<String> prompts;

  /// Null disables the chips, e.g. while a reply is on its way.
  final ValueChanged<String>? onSelected;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: const AiCapsLabel('Try asking', color: AppColors.mutedGreen),
        ),
        SizedBox(height: v(10)),
        Wrap(
          spacing: v(8),
          runSpacing: v(8),
          children: [
            for (final prompt in prompts)
              Semantics(
                button: true,
                enabled: onSelected != null,
                label: 'Ask: $prompt',
                excludeSemantics: true,
                child: Material(
                  color: onSelected == null
                      ? AppColors.yellow.withValues(alpha: .6)
                      : AppColors.yellow,
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onSelected == null
                        ? null
                        : () => onSelected!(prompt),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: v(34)),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: v(14),
                          vertical: v(7),
                        ),
                        child: Text(
                          prompt,
                          style: TextStyle(
                            color: AppColors.darkGreen,
                            fontSize: AppResponsive.font(context, 14),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Centered muted line, e.g. "Today · Based on your latest food log".
class AiConversationMeta extends StatelessWidget {
  const AiConversationMeta(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: AppColors.mutedGreen,
          fontSize: AppResponsive.font(context, 13),
        ),
      ),
    );
  }
}

/// The assistant's grey bubble with animated dots while a reply is being
/// prepared, on the left like a messaging app (owner request, 2026-12-03).
class AiReplyPendingBubble extends StatelessWidget {
  const AiReplyPendingBubble({super.key});

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Semantics(
      liveRegion: true,
      label: 'NutriVision AI is preparing a reply',
      excludeSemantics: true,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: v(18), vertical: v(16)),
          decoration: BoxDecoration(
            color: AppColors.chatGrey,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(v(24)),
              topRight: Radius.circular(v(24)),
              bottomRight: Radius.circular(v(24)),
              bottomLeft: Radius.circular(v(6)),
            ),
          ),
          child: const AiTypingDots(),
        ),
      ),
    );
  }
}

/// Three dots that rise in turn, like "typing…"; still when the system turns
/// animations off.
class AiTypingDots extends StatefulWidget {
  const AiTypingDots({super.key});

  @override
  State<AiTypingDots> createState() => _AiTypingDotsState();
}

class _AiTypingDotsState extends State<AiTypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) SizedBox(width: v(5)),
            Transform.translate(
              offset: Offset(0, -v(3) * _lift(_controller.value, i)),
              child: Container(
                width: v(8),
                height: v(8),
                decoration: const BoxDecoration(
                  color: AppColors.mutedGreen,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 0–1 lift of dot [index] at [t], each dot a third of a cycle later.
  static double _lift(double t, int index) {
    final phase = (t - index / 3) % 1;
    return phase < .5 ? (phase < .25 ? phase * 4 : (0.5 - phase) * 4) : 0;
  }
}

/// Inline failure message with a retry action.
class AiStatusMessage extends StatelessWidget {
  const AiStatusMessage({
    super.key,
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(v(20)),
      decoration: BoxDecoration(
        color: AppColors.surfaceGreen,
        borderRadius: BorderRadius.circular(v(28)),
      ),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.darkGreen,
              fontSize: AppResponsive.font(context, 16),
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: v(8)),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.darkGreen,
              minimumSize: Size(0, v(44)),
            ),
            child: Text(
              actionLabel,
              style: TextStyle(
                fontSize: AppResponsive.font(context, 14),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// White pill input with a lime send button and the disclaimer below.
class AiComposer extends StatelessWidget {
  const AiComposer({
    super.key,
    required this.controller,
    required this.onSend,
    this.hintText = 'Could you suggest another dinner?',
  });

  final TextEditingController controller;

  /// Null disables sending, e.g. while a reply is on its way.
  final ValueChanged<String>? onSend;
  final String hintText;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    final sendSize = v(48);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          constraints: BoxConstraints(minHeight: v(60)),
          padding: EdgeInsets.only(left: v(22), right: v(6)),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(v(32)),
            border: Border.all(color: AppColors.borderGreen),
          ),
          child: Row(
            children: [
              Expanded(
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller,
                  builder: (context, value, _) => TextField(
                    controller: controller,
                    textDirection: aiTextDirectionOf(value.text),
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    textCapitalization: TextCapitalization.sentences,
                    onSubmitted: onSend,
                    style: TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: AppResponsive.font(context, 15),
                    ),
                    decoration: InputDecoration(
                      hintText: hintText,
                      hintMaxLines: 1,
                      hintStyle: TextStyle(
                        color: AppColors.mutedGreen,
                        fontSize: AppResponsive.font(context, 15),
                      ),
                      filled: false,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: v(14)),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              ),
              SizedBox(width: v(8)),
              Semantics(
                button: true,
                enabled: onSend != null,
                label: 'Send message',
                excludeSemantics: true,
                child: Material(
                  color: onSend == null
                      ? AppColors.lime.withValues(alpha: .5)
                      : AppColors.lime,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onSend == null
                        ? null
                        : () => onSend!(controller.text),
                    child: SizedBox(
                      width: sendSize,
                      height: sendSize,
                      child: Icon(
                        Icons.arrow_upward_rounded,
                        color: AppColors.green,
                        size: v(24),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: v(10)),
        Text(
          'AI can make mistakes. Nutrition is estimated, not medical advice.',
          style: TextStyle(
            color: AppColors.mutedGreen,
            fontSize: AppResponsive.font(context, 12),
          ),
        ),
      ],
    );
  }
}
