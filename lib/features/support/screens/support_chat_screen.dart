import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/app_image_icon.dart';
import '../../../core/widgets/movezo_text_field.dart';
import '../../../routes/app_navigator.dart';
import '../../finding_driver/widgets/shipment_help_sheet.dart';
import '../model/support_catalog.dart';
import '../model/support_ticket.dart';
import '../widgets/support_widgets.dart';
import 'support_screen.dart';

/// One bubble of the support conversation.
class SupportChatMessage {
  const SupportChatMessage({
    required this.text,
    required this.fromCustomer,
    this.at,
  });

  final String text;
  final bool fromCustomer;
  final DateTime? at;

  /// The conversation the server holds for [ticket]: the customer's
  /// description first, then each customer-visible reply from support in
  /// order (history remarks, else the latest `response`).
  static List<SupportChatMessage> fromTicket(SupportTicket ticket) {
    final messages = <SupportChatMessage>[];
    final description = ticket.description?.trim() ?? '';
    if (description.isNotEmpty) {
      messages.add(
        SupportChatMessage(
          text: description,
          fromCustomer: true,
          at: ticket.createdAt,
        ),
      );
    }
    var hasReply = false;
    for (final event in ticket.history) {
      final reply = event.response?.trim() ?? '';
      if (reply.isEmpty) continue;
      hasReply = true;
      messages.add(
        SupportChatMessage(
          text: reply,
          fromCustomer: false,
          at: event.createdAt,
        ),
      );
    }
    final latest = ticket.response?.trim() ?? '';
    if (!hasReply && latest.isNotEmpty) {
      messages.add(
        SupportChatMessage(
          text: latest,
          fromCustomer: false,
          at: ticket.updatedAt,
        ),
      );
    }
    return messages;
  }
}

/// "Movezo Support" conversation (Figma frame 140) for one support ticket.
///
/// The backend has no ticket-chat API yet, so the thread is built from what
/// the ticket holds (the customer's description and support's replies) and
/// the reply box explains that sending is not available instead of dropping
/// the message.
class SupportChatScreen extends StatelessWidget {
  const SupportChatScreen({required this.ticket, super.key});

  final SupportTicket ticket;

  Future<void> _call(BuildContext context) async {
    final phone = await loadPublishedSupportPhone();
    if (!context.mounted) return;
    if (phone == null) {
      _snack(context, 'help_support_phone_unavailable'.tr());
      return;
    }
    var launched = false;
    try {
      launched = await launchUrl(
        Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^\d+]'), '')),
      );
    } catch (_) {
      launched = false;
    }
    if (!context.mounted || launched) return;
    _snack(context, 'call_dialer_failed'.tr());
  }

  void _snack(BuildContext context, String text) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: supportSnackText(text),
            behavior: SnackBarBehavior.floating,
          ),
        );

  @override
  Widget build(BuildContext context) {
    final messages = SupportChatMessage.fromTicket(ticket);
    return Scaffold(
      backgroundColor: colorbackground,
      body: SafeArea(
        child: Column(
          children: [
            _Header(
              onBack: () => AppNavigator.pop(context),
              onCall: () => _call(context),
              onSolve: () => showSupportComingSoon(context),
            ),
            Expanded(
              child: messages.isEmpty
                  ? Center(
                      child: Text(
                        'support_ticket_no_response'.tr(),
                        textAlign: TextAlign.center,
                        style: supportText(11, FontWeight.w400, supportMuted),
                      ),
                    )
                  : ListView(
                      key: const ValueKey('support-chat-messages'),
                      padding: const EdgeInsets.fromLTRB(
                        MovezoLayout.pageHorizontalPadding,
                        12,
                        MovezoLayout.pageHorizontalPadding,
                        12,
                      ),
                      children: [
                        for (final message in messages)
                          _Bubble(message: message),
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'support_chat_unavailable'.tr(),
                            textAlign: TextAlign.center,
                            style: supportText(
                              10,
                              FontWeight.w400,
                              supportMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      // Pinned to the bottom; Scaffold lifts it above the keyboard.
      bottomNavigationBar: SafeArea(
        top: false,
        child: _Composer(
          onSend: () => _snack(context, 'support_chat_unavailable'.tr()),
        ),
      ),
    );
  }
}

/// One chip a Movezo Support message offers as a quick reply.
class _ChatOption {
  const _ChatOption({
    required this.key,
    required this.label,
    required this.onTap,
  });

  final String key;
  final String label;
  final VoidCallback onTap;
}

class _ChatTurn {
  const _ChatTurn({required this.message, this.options = const []});

  final SupportChatMessage message;
  final List<_ChatOption> options;
}

/// "Chat with Support" on Help & Support: a conversation that opens with
/// Movezo Support's own greeting and the six help categories as quick
/// replies. Picking one shows that category's common issues, and an issue
/// opens its Raise Query form. (The backend has no live chat yet, so typing
/// says so, like the ticket chat.)
class SupportHelpChatScreen extends StatefulWidget {
  const SupportHelpChatScreen({super.key});

  @override
  State<SupportHelpChatScreen> createState() => _SupportHelpChatScreenState();
}

class _SupportHelpChatScreenState extends State<SupportHelpChatScreen> {
  final _scroll = ScrollController();
  final _turns = <_ChatTurn>[];

  @override
  void initState() {
    super.initState();
    _turns.add(
      _ChatTurn(
        message: SupportChatMessage(
          text: '',
          fromCustomer: false,
          at: DateTime.now(),
        ),
        options: _categoryOptions(),
      ),
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  List<_ChatOption> _categoryOptions() => [
    for (final category in supportCategories)
      _ChatOption(
        key: 'support-chat-category-${category.id}',
        label: category.titleKey.tr(),
        onTap: () => _pickCategory(category),
      ),
  ];

  void _pickCategory(SupportCategory category) {
    setState(() {
      _turns.add(
        _ChatTurn(
          message: SupportChatMessage(
            text: category.titleKey.tr(),
            fromCustomer: true,
            at: DateTime.now(),
          ),
        ),
      );
      _turns.add(
        _ChatTurn(
          message: SupportChatMessage(
            text: 'support_bot_category'.tr(args: [category.titleKey.tr()]),
            fromCustomer: false,
            at: DateTime.now(),
          ),
          options: [
            for (final issue in category.issues)
              _ChatOption(
                key: 'support-chat-issue-${issue.id}',
                label: issue.titleKey.tr(),
                onTap: () => openSupportIssue(context, category, issue),
              ),
            _ChatOption(
              key: 'support-chat-other-topics',
              label: 'support_bot_other_topics'.tr(),
              onTap: _showTopics,
            ),
          ],
        ),
      );
    });
    _scrollToEnd();
  }

  void _showTopics() {
    setState(() {
      _turns.add(
        _ChatTurn(
          message: SupportChatMessage(
            text: 'support_bot_other_topics'.tr(),
            fromCustomer: true,
            at: DateTime.now(),
          ),
        ),
      );
      _turns.add(
        _ChatTurn(
          message: SupportChatMessage(
            text: 'support_bot_greeting'.tr(),
            fromCustomer: false,
            at: DateTime.now(),
          ),
          options: _categoryOptions(),
        ),
      );
    });
    _scrollToEnd();
  }

  void _scrollToEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  });

  Future<void> _call() async {
    final phone = await loadPublishedSupportPhone();
    if (!mounted) return;
    if (phone == null) {
      _snack('help_support_phone_unavailable'.tr());
      return;
    }
    var launched = false;
    try {
      launched = await launchUrl(
        Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^\d+]'), '')),
      );
    } catch (_) {
      launched = false;
    }
    if (!mounted || launched) return;
    _snack('call_dialer_failed'.tr());
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: supportSnackText(text),
        behavior: SnackBarBehavior.floating,
      ),
    );

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const ValueKey('support-help-chat'),
    backgroundColor: colorbackground,
    body: SafeArea(
      child: Column(
        children: [
          _Header(
            onBack: () => AppNavigator.pop(context),
            onCall: _call,
            onSolve: () => showSupportComingSoon(context),
          ),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(
                MovezoLayout.pageHorizontalPadding,
                12,
                MovezoLayout.pageHorizontalPadding,
                12,
              ),
              children: [
                for (final (index, turn) in _turns.indexed) ...[
                  _Bubble(
                    message: index == 0
                        ? SupportChatMessage(
                            text: 'support_bot_greeting'.tr(),
                            fromCustomer: false,
                            at: turn.message.at,
                          )
                        : turn.message,
                  ),
                  // Only the latest question is still open for an answer.
                  if (index == _turns.length - 1 && turn.options.isNotEmpty)
                    _Options(options: turn.options),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: _Composer(onSend: () => _snack('support_chat_unavailable'.tr())),
    ),
  );
}

/// Quick-reply chips under a Movezo Support message.
class _Options extends StatelessWidget {
  const _Options({required this.options});

  final List<_ChatOption> options;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final option in options)
          InkWell(
            key: ValueKey(option.key),
            onTap: option.onTap,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: supportBlue),
              ),
              child: Text(
                option.label,
                style: supportText(12, FontWeight.w600, supportBlue),
              ),
            ),
          ),
      ],
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header({
    required this.onBack,
    required this.onCall,
    required this.onSolve,
  });

  final VoidCallback onBack;
  final VoidCallback onCall;
  final VoidCallback onSolve;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      MovezoLayout.pageHorizontalPadding,
      12,
      MovezoLayout.pageHorizontalPadding,
      8,
    ),
    child: Row(
      children: [
        InkWell(
          key: const ValueKey('support-chat-back'),
          onTap: onBack,
          child: const Padding(
            padding: EdgeInsets.all(4),
            child: Icon(Icons.chevron_left, size: 26, color: supportTitle),
          ),
        ),
        const SizedBox(width: 4),
        Container(
          width: 36,
          height: 36,
          padding: const EdgeInsets.all(6),
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: Image.asset(CommonImages.movzologo, fit: BoxFit.contain),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'support_chat_title'.tr(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: supportText(15, FontWeight.w700),
          ),
        ),
        InkWell(
          key: const ValueKey('support-chat-call'),
          onTap: onCall,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: supportCardBorder),
            ),
            child: const AppImageIcon(
              CommonImages.phone,
              size: 20,
              color: supportTitle,
            ),
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          key: const ValueKey('support-chat-solve'),
          onTap: onSolve,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFE6EBFF),
              borderRadius: BorderRadius.circular(8),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 72),
              child: Text(
                'support_chat_solve'.tr(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: supportText(11, FontWeight.w600, supportBlue),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final SupportChatMessage message;

  @override
  Widget build(BuildContext context) {
    final mine = message.fromCustomer;
    final time = message.at == null
        ? null
        : DateFormat('hh:mm a').format(message.at!).localizeDigits(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.78,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                gradient: mine
                    ? const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [supportBlue, supportBlueDark],
                      )
                    : null,
                color: mine ? null : const Color(0xFFF1F3F8),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                message.text,
                style: supportText(
                  12,
                  FontWeight.w400,
                  mine ? Colors.white : supportTitle,
                ),
              ),
            ),
          ),
          if (time != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                time,
                style: supportText(9, FontWeight.w400, supportMuted),
              ),
            ),
        ],
      ),
    );
  }
}

/// Reply bar pinned to the bottom of the screen (it rides above the
/// keyboard). The text field is real, but sending is not available yet, so
/// Send keeps the typed text and says why.
class _Composer extends StatefulWidget {
  const _Composer({required this.onSend});

  final VoidCallback onSend;

  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(
      MovezoLayout.pageHorizontalPadding,
      10,
      MovezoLayout.pageHorizontalPadding,
      10,
    ),
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: supportCardBorder)),
    ),
    child: Row(
      children: [
        Expanded(
          child: MovezoTextField(
            key: const ValueKey('support-chat-input'),
            controller: _controller,
            textInputAction: TextInputAction.send,
            onFieldSubmitted: (_) => widget.onSend(),
            style: supportText(13, FontWeight.w400),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              hintText: 'support_chat_reply'.tr(),
              hintStyle: supportText(13, FontWeight.w400, supportMuted),
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
        const SizedBox(width: 8),
        const AppImageIcon(
          CommonImages.addImage,
          size: 22,
          color: supportMuted,
        ),
        const SizedBox(width: 12),
        InkWell(
          key: const ValueKey('support-chat-send'),
          onTap: widget.onSend,
          customBorder: const CircleBorder(),
          child: Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [supportBlue, supportBlueDark],
              ),
            ),
            child: const Icon(
              Icons.chevron_right,
              color: Colors.white,
              size: 26,
            ),
          ),
        ),
      ],
    ),
  );
}
