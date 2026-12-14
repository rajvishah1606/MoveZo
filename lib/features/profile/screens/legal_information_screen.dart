import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utils/app_logger.dart';
import '../../../core/utlis/localization_extension.dart';
import '../../../core/services/published_content.dart';

/// In-app page for admin-published text: Privacy Policy, Terms &
/// Conditions, and the Help & Support description (Profile → Help & Support).
///
/// With [loadDocuments] the text comes from the API; while it loads a
/// spinner shows, and when it fails or returns nothing the localized
/// [bodyKey] text is shown instead (with Retry after a failure).
class LegalInformationScreen extends StatefulWidget {
  const LegalInformationScreen({
    required this.titleKey,
    required this.bodyKey,
    this.loadDocuments,
    super.key,
  });

  final String titleKey;
  final String bodyKey;
  final Future<List<PublishedContent>> Function()? loadDocuments;

  @override
  State<LegalInformationScreen> createState() => _LegalInformationScreenState();
}

class _LegalInformationScreenState extends State<LegalInformationScreen> {
  List<PublishedContent> _documents = const [];
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final load = widget.loadDocuments;
    if (load == null) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final documents = await load();
      if (!mounted) return;
      setState(() => _documents = documents);
    } catch (error) {
      AppLogger.debug('Unable to load ${widget.titleKey}: $error');
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (_loading) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (_documents.isEmpty) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.bodyKey.tr(), style: _bodyStyle),
          if (_failed)
            TextButton(
              key: const ValueKey('legal-retry'),
              onPressed: _load,
              child: Text('retry'.tr()),
            ),
        ],
      );
    } else {
      final showTitles = _documents.length > 1;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < _documents.length; i++) ...[
            if (i > 0) const SizedBox(height: 20),
            if (showTitles && _documents[i].title.isNotEmpty) ...[
              Text(
                _documents[i].title,
                style: const TextStyle(
                  color: Color(0xFF1F1F1F),
                  fontSize: Fonts.sizeBold,
                  fontWeight: FontWeight.w700,
                  fontFamily: Fonts.satoshiBold,
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (_documents[i].updatedAt != null) ...[
              Text(
                'legal_last_updated'
                    .tr(
                      args: [
                        intl.DateFormat(
                          'd MMM yyyy',
                        ).format(_documents[i].updatedAt!),
                      ],
                    )
                    .localizeDigits(context),
                style: const TextStyle(
                  color: Color(0xFF9A9DA6),
                  fontSize: Fonts.sizeCaption,
                ),
              ),
              const SizedBox(height: 10),
            ],
            SelectableText(_documents[i].content, style: _bodyStyle),
          ],
        ],
      );
    }

    return Scaffold(
      backgroundColor: colorbackground,
      appBar: CommonAppBar(title: widget.titleKey),
      body: RefreshIndicator(
        onRefresh: widget.loadDocuments == null ? () async {} : _load,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(MovezoLayout.pageHorizontalPadding),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: body,
          ),
        ),
      ),
    );
  }

  static const _bodyStyle = TextStyle(
    color: Color(0xFF4F4F53),
    fontSize: Fonts.sizeRegular,
    height: 1.5,
  );
}
