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
  const AiMessageText(this.text, {super.key, this.formatted = false});

  final String text;
  final bool formatted;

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
    final style = _bubbleTextStyle(context);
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

/// White assistant bubble: "NUTRIVISION AI", the message, and optional
/// extra content (a profile chip or a muted note).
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
    return Semantics(
      container: true,
      label: 'NutriVision AI said',
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(v(16), v(18), v(16), v(18)),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(v(30)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AiCapsLabel(
              'NutriVision AI',
              icon: Icons.chat_bubble_outline_rounded,
            ),
            SizedBox(height: v(8)),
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
    );
  }
}

/// Soft green user bubble aligned to the right with a "YOU" label.
class AiUserBubble extends StatelessWidget {
  const AiUserBubble({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Align(
      alignment: Alignment.centerRight,
      child: FractionallySizedBox(
        widthFactor: .81,
        alignment: Alignment.centerRight,
        child: Semantics(
          container: true,
          label: 'You said',
          child: Container(
            padding: EdgeInsets.fromLTRB(v(16), v(16), v(16), v(18)),
            decoration: BoxDecoration(
              color: AppColors.softGreen,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(v(30)),
                topRight: Radius.circular(v(30)),
                bottomLeft: Radius.circular(v(30)),
                bottomRight: Radius.circular(v(4)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AiCapsLabel('You', color: AppColors.mutedGreen),
                SizedBox(height: v(8)),
                AiMessageText(text),
              ],
            ),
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

/// Assistant bubble shown while a reply is being prepared.
class AiReplyPendingBubble extends StatelessWidget {
  const AiReplyPendingBubble({super.key});

  @override
  Widget build(BuildContext context) {
    double v(double base) => AppResponsive.value(context, base);
    return Semantics(
      liveRegion: true,
      label: 'NutriVision AI is preparing a reply',
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(v(22), v(18), v(22), v(18)),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(v(30)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: v(18),
              height: v(18),
              child: const CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.green,
              ),
            ),
            SizedBox(width: v(12)),
            Expanded(
              child: Text(
                'Preparing a reply…',
                style: TextStyle(
                  color: AppColors.mutedGreen,
                  fontSize: AppResponsive.font(context, 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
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
