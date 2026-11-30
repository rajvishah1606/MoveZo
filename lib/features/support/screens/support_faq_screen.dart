import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_images.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/widgets/movezo_text_field.dart';
import '../provider/support_faq_provider.dart';
import '../widgets/support_widgets.dart';

/// Customer FAQ accordion backed by public `GET /api/v2/faqs`.
class SupportFaqScreen extends StatefulWidget {
  const SupportFaqScreen({this.provider, super.key});

  final SupportFaqProvider? provider;

  @override
  State<SupportFaqScreen> createState() => _SupportFaqScreenState();
}

class _SupportFaqScreenState extends State<SupportFaqScreen> {
  late final SupportFaqProvider _provider =
      widget.provider ?? SupportFaqProvider();
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final Set<int> _expanded = {};
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 300) _provider.loadMore();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _provider.load();
    });
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _expanded.clear();
      _provider.load(search: value);
    });
    setState(() {});
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    if (widget.provider == null) _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: colorbackground,
    appBar: CommonAppBar(
      title: 'support_faqs'.tr(),
      subtitle: 'support_faqs_subtitle'.tr(),
      subtitleMaxLines: 2,
    ),
    body: ListenableBuilder(
      listenable: _provider,
      builder: (context, _) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              MovezoLayout.pageHorizontalPadding,
              8,
              MovezoLayout.pageHorizontalPadding,
              12,
            ),
            child: SupportCard(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: MovezoTextField(
                key: const ValueKey('faq-search'),
                controller: _search,
                onChanged: _onSearchChanged,
                textInputAction: TextInputAction.search,
                style: supportText(12, FontWeight.w400, supportTitle),
                textAlignVertical: TextAlignVertical.center,
                decoration: supportSearchDecoration(
                  hint: 'faq_search_hint'.tr(),
                  suffix: _search.text.isEmpty
                      ? null
                      : IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          onPressed: () {
                            _search.clear();
                            _onSearchChanged('');
                          },
                          icon: const SupportImage(
                            CommonImages.clear,
                            size: 14,
                            color: supportMuted,
                          ),
                        ),
                ),
              ),
            ),
          ),
          Expanded(child: _body()),
        ],
      ),
    ),
  );

  Widget _body() {
    if (_provider.isLoading && _provider.items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: () => _provider.load(search: _search.text),
      child: ListView.separated(
        key: const ValueKey('faq-list'),
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          MovezoLayout.pageHorizontalPadding,
          0,
          MovezoLayout.pageHorizontalPadding,
          24,
        ),
        itemCount: _provider.items.isEmpty ? 1 : _provider.items.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          if (_provider.items.isEmpty) return _emptyState();
          if (index == _provider.items.length) {
            if (_provider.isLoadingMore) {
              return const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (_provider.error != null && _provider.hasMore) {
              return Center(
                child: TextButton(
                  onPressed: _provider.loadMore,
                  child: supportButtonText('retry'.tr()),
                ),
              );
            }
            return const SizedBox.shrink();
          }
          final faq = _provider.items[index];
          final expanded = _expanded.contains(faq.id);
          return SupportCard(
            key: ValueKey('faq-${faq.id}'),
            onTap: () => setState(() {
              expanded ? _expanded.remove(faq.id) : _expanded.add(faq.id);
            }),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        faq.question,
                        style: supportText(12, FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedRotation(
                      turns: expanded ? .5 : 0,
                      duration: const Duration(milliseconds: 180),
                      child: const Icon(
                        Icons.keyboard_arrow_down,
                        color: supportTitle,
                      ),
                    ),
                  ],
                ),
                AnimatedCrossFade(
                  firstChild: const SizedBox(width: double.infinity),
                  secondChild: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      faq.answer,
                      key: ValueKey('faq-answer-${faq.id}'),
                      style: supportText(11, FontWeight.w400, supportMuted),
                    ),
                  ),
                  crossFadeState: expanded
                      ? CrossFadeState.showSecond
                      : CrossFadeState.showFirst,
                  duration: const Duration(milliseconds: 180),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _emptyState() => Padding(
    padding: const EdgeInsets.only(top: 96),
    child: Column(
      key: const ValueKey('faq-empty'),
      children: [
        const SupportIconBadge(CommonImages.chat_Square, size: 40),
        const SizedBox(height: 12),
        Text(
          _provider.error ?? 'faq_empty'.tr(),
          textAlign: TextAlign.center,
          style: supportText(11, FontWeight.w400, supportMuted),
        ),
        if (_provider.error != null)
          TextButton(
            onPressed: () => _provider.load(search: _search.text),
            child: supportButtonText('retry'.tr()),
          ),
      ],
    ),
  );
}
