import 'dart:async';
import '../../../core/constants/common_font.dart';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/widgets/movezo_text_field.dart';
import '../../finding_driver/provider/finding_driver_provider.dart';
import '../model/trip_chat_message.dart';

class CustomerTripChatScreen extends StatefulWidget {
  const CustomerTripChatScreen({
    required this.tripId,
    this.driverName = '',
    this.orderLabel = '',
    super.key,
  });

  final int tripId;
  final String driverName;

  /// Customer-facing order reference shown under the driver name.
  final String orderLabel;

  @override
  State<CustomerTripChatScreen> createState() => _CustomerTripChatScreenState();
}

class _CustomerTripChatScreenState extends State<CustomerTripChatScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  FindingDriverProvider? _provider;
  int _lastMessageCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _provider = context.read<FindingDriverProvider>()..addListener(_onChat);
      unawaited(_provider!.joinChat(widget.tripId));
    });
  }

  void _onChat() {
    final count = _provider?.chatMessages.length ?? 0;
    if (count != _lastMessageCount) {
      _lastMessageCount = count;
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
    }
  }

  void _scrollToEnd() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  Future<void> _send(FindingDriverProvider provider) async {
    final value = _messageController.text;
    if (value.trim().isEmpty) return;
    if (await provider.sendChatMessage(widget.tripId, value)) {
      _messageController.clear();
    }
  }

  @override
  void dispose() {
    _provider?.removeListener(_onChat);
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FindingDriverProvider>();
    final title = widget.driverName.trim().isEmpty
        ? 'trip_chat_title'.tr()
        : widget.driverName;
    final orderLabel = widget.orderLabel.trim();
    final subtitle = orderLabel.isEmpty
        ? 'trip_chat_subtitle'.tr()
        : 'trip_chat_order_id'.tr(args: [orderLabel]);
    return Scaffold(
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        titleWidget: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF1F1F1F),
                fontSize: Fonts.sizeBold,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle.localizeDigits(context),
              key: const ValueKey('trip-chat-order-id'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF75787E),
                fontSize: Fonts.sizeRegular,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          if (provider.chatError != null)
            Container(
              width: double.infinity,
              color: const Color(0xFFFFECEC),
              padding: const EdgeInsets.symmetric(
                horizontal: MovezoLayout.pageHorizontalPadding,
                vertical: 9,
              ),
              child: Text(
                provider.chatError!,
                style: const TextStyle(
                  color: _errorColor,
                  fontSize: Fonts.sizeRegular,
                ),
              ),
            ),
          Expanded(
            child: provider.isJoiningChat && provider.chatMessages.isEmpty
                ? Center(
                    child: CircularProgressIndicator(color: colorsecondary),
                  )
                : provider.chatMessages.isEmpty
                ? _ChatNotice(
                    icon: Icons.chat_bubble_outline_rounded,
                    text: 'trip_chat_empty'.tr(),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(
                      MovezoLayout.pageHorizontalPadding,
                      8,
                      MovezoLayout.pageHorizontalPadding,
                      16,
                    ),
                    itemCount: provider.chatMessages.length,
                    itemBuilder: (_, index) {
                      final messages = provider.chatMessages;
                      final message = messages[index];
                      final mine = message.isMine(provider.customerId);
                      // Tighter gap inside a run of messages from one sender.
                      final sameSenderNext =
                          index + 1 < messages.length &&
                          messages[index + 1].isMine(provider.customerId) ==
                              mine;
                      return _MessageBubble(
                        message: message,
                        mine: mine,
                        bottomGap: sameSenderNext ? 4 : 12,
                      );
                    },
                  ),
          ),
          // The white input bar runs to the screen edge; only its content
          // respects the bottom safe area.
          DecoratedBox(
            decoration: movezoBottomSurfaceDecoration,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  MovezoLayout.pageHorizontalPadding,
                  12,
                  MovezoLayout.pageHorizontalPadding,
                  12,
                ),
                child: provider.isChatClosed
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          'trip_chat_closed'.tr(),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: colorLabel,
                            fontSize: Fonts.sizeRegular,
                          ),
                        ),
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: MovezoTextField(
                              controller: _messageController,
                              minLines: 1,
                              maxLines: 4,
                              textCapitalization: TextCapitalization.sentences,
                              textInputAction: TextInputAction.newline,
                              style: const TextStyle(
                                fontSize: Fonts.sizeBold,
                                height: 1.3,
                              ),
                              decoration: InputDecoration(
                                hintText: 'trip_chat_hint'.tr(),
                                hintStyle: const TextStyle(
                                  fontSize: Fonts.sizeRegular,
                                ),
                                isDense: true,
                                filled: true,
                                fillColor: const Color(0xFFF5F6F8),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 13,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox.square(
                            dimension: _inputHeight,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: primaryGradient,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: IconButton(
                                key: const ValueKey('trip-chat-send'),
                                onPressed: provider.isSendingChat
                                    ? null
                                    : () => _send(provider),
                                icon: provider.isSendingChat
                                    ? const SizedBox.square(
                                        dimension: 18,
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.send_rounded,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const double _inputHeight = 44;
const Color _errorColor = Color(0xFFD92D20);
const Color _incomingBorder = Color(0xFFEDEDED);
const Color _messageDark = Color(0xFF1F1F1F);

class _ChatNotice extends StatelessWidget {
  const _ChatNotice({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: MovezoLayout.pageHorizontalPadding,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: Color(0xFFEFF1FD),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: colorsecondary, size: 26),
          ),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: colorLabel, fontSize: Fonts.sizeRegular),
          ),
        ],
      ),
    ),
  );
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.mine,
    this.bottomGap = 12,
  });

  final TripChatMessage message;
  final bool mine;
  final double bottomGap;

  @override
  Widget build(BuildContext context) {
    final time = message.createdAt == null
        ? null
        : DateFormat(
            'hh:mm a',
          ).format(message.createdAt!.toLocal()).localizeDigits(context);
    final meta = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (time != null)
          Text(
            time,
            style: TextStyle(
              color: mine ? Colors.white.withValues(alpha: .75) : colorLabel,
              fontSize: Fonts.sizeRegular,
            ),
          ),
        if (mine) ...[
          const SizedBox(width: 4),
          Icon(
            message.pending
                ? Icons.schedule_rounded
                : message.readAt == null
                ? Icons.done_rounded
                : Icons.done_all_rounded,
            size: 14,
            color: message.readAt == null
                ? Colors.white.withValues(alpha: .75)
                : const Color(0xFF9ED5FF),
          ),
        ],
      ],
    );
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .75,
        ),
        margin: EdgeInsets.only(bottom: bottomGap),
        padding: const EdgeInsets.fromLTRB(12, 8, 10, 6),
        decoration: BoxDecoration(
          color: mine ? colorsecondary : Colors.white,
          border: mine ? null : Border.all(color: _incomingBorder),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(mine ? 16 : 4),
            bottomRight: Radius.circular(mine ? 4 : 16),
          ),
        ),
        // Time and ticks sit beside a short message and drop below a long
        // one, so bubbles shrink to their text.
        child: Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 8,
          runSpacing: 2,
          children: [
            Text(
              message.message,
              style: TextStyle(
                color: mine ? Colors.white : _messageDark,
                fontSize: Fonts.sizeBold,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
            meta,
          ],
        ),
      ),
    );
  }
}
