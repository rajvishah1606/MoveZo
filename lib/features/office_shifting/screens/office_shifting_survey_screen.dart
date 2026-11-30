import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:movezo/routes/app_navigator.dart';
import 'package:movezo/core/widgets/movezo_bottom_sheet.dart';
import 'package:movezo/core/widgets/movezo_info_button.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../provider/office_shifting_provider.dart';
import '../widgets/office_flow_widgets.dart';
import 'office_shifting_bids_screen.dart';

class OfficeShiftingSurveyScreen extends StatelessWidget {
  const OfficeShiftingSurveyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OfficeShiftingProvider>();
    return OfficeFlowScaffold(
      title: 'office_survey'.tr(),
      subtitle: 'It helps us to understand the shipment',
      step: 3,
      buttonLabel: 'office_schedule_survey'.tr(),
      isLoading: provider.isLoading,
      errorMessage: provider.errorMessage,
      onContinue: () async {
        provider.clearError();
        final surveyStart = provider.surveyStartDateTime;
        if (provider.surveyType.isEmpty || surveyStart == null) {
          provider.setError('Please select the survey type, date, and time.');
          return;
        }
        final moveDate = provider.moveDate;
        if (moveDate != null &&
            !DateUtils.dateOnly(surveyStart).isBefore(moveDate)) {
          provider.setError(
            'v_survey_before_move'.tr(args: [officeShortDate(moveDate)]),
          );
          return;
        }
        if (surveyStart.isBefore(DateTime.now())) {
          provider.setError('office_survey_time_past'.tr());
          return;
        }
        if (!await provider.scheduleSurvey() || !context.mounted) return;
        _chooseBooking(context);
      },
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OfficeCard(
            child: Column(
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _SurveyTypeCard(
                          image:
                              'assets/images/office_shifting/survey_video.png',
                          imageSize: const Size(34, 60),
                          badge: 'Recommended',
                          title: 'office_video_survey'.tr(),
                          subtitle: 'office_video_survey_subtitle'.tr(),
                          tags: const ['Fast', 'Free', '15–20 min'],
                          selected: provider.surveyType == 'video',
                          onTap: () => provider.setSurveyType('video'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _SurveyTypeCard(
                          image:
                              'assets/images/office_shifting/survey_home.png',
                          imageSize: const Size(70, 53),
                          title: 'office_home_visit'.tr(),
                          subtitle: 'office_home_visit_subtitle'.tr(),
                          tags: const ['Accurate', 'Free', '30–60 min'],
                          selected: provider.surveyType == 'home',
                          onTap: () => provider.setSurveyType('home'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                OfficeDateChoicePanel(
                  label: 'office_survey_slot'.tr(),
                  info: MovezoInfo.surveySlot,
                  selected: provider.surveyDate,
                  // Before the move.
                  lastDayOffset: provider.moveDate == null
                      ? 365
                      : provider.moveDate!
                                .difference(DateUtils.dateOnly(DateTime.now()))
                                .inDays -
                            1,
                  onSelected: provider.setSurveyDate,
                ),
                const SizedBox(height: 10),
                OfficeTimeChoicePanel(
                  label: 'office_preferred_time'.tr(),
                  info: MovezoInfo.officeTimeSlot,
                  selected: provider.surveyTime,
                  onSelected: (label, code) =>
                      provider.setSurveyTime(label, code: code),
                ),
                const SizedBox(height: 10),
                Text(
                  'office_survey_free'.tr(),
                  textAlign: TextAlign.center,
                  style: officeText(
                    8,
                    FontWeight.w400,
                    const Color(0xFF4F4F53),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 21),
          Text(
            'office_what_happens'.tr(),
            style: officeText(12, FontWeight.w700),
          ),
          const SizedBox(height: 13),
          OfficeCard(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            child: IntrinsicHeight(
              child: Row(
                children: const [
                  _SurveyBenefit(
                    icon: Icons.inventory_2_outlined,
                    label: 'Inventory check',
                  ),
                  _BenefitDivider(),
                  _SurveyBenefit(
                    icon: Icons.open_in_full,
                    label: 'Size & access',
                  ),
                  _BenefitDivider(),
                  _SurveyBenefit(
                    icon: Icons.description_outlined,
                    label: 'Special needs',
                  ),
                  _BenefitDivider(),
                  _SurveyBenefit(
                    icon: Icons.verified_user_outlined,
                    label: 'Firm quote',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _chooseBooking(BuildContext context) {
    showMovezoModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 25, 20, 25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'office_quote_bidding'.tr(),
                          style: officeText(14, FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'office_quote_bidding_subtitle'.tr(),
                          style: officeText(
                            10,
                            FontWeight.w400,
                            const Color(0xFF75787E),
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () => Navigator.pop(sheetContext),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        border: Border.all(color: const Color(0xFFEDEDED)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const AppImageIcon(CommonImages.clear, size: 16),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),
              _BookingChoice(
                image: 'assets/images/office_shifting/quote_instant.png',
                title: 'office_instant_price'.tr(),
                badge: 'Recommended',
                subtitle: 'office_instant_price_subtitle'.tr(),
                tags: const [
                  'Quick booking',
                  'Transparent pricing',
                  'No negotiation',
                ],
                onTap: () => _openBids(context, sheetContext),
              ),
              const SizedBox(height: 10),
              _BookingChoice(
                image: 'assets/images/office_shifting/quote_bids.png',
                title: 'office_get_bids'.tr(),
                badge: 'Save more',
                subtitle: 'office_get_bids_subtitle'.tr(),
                tags: const [
                  'Best prices',
                  'Verified partners',
                  'Compare & choose',
                ],
                selected: true,
                onTap: () => _openBids(context, sheetContext),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openBids(BuildContext context, BuildContext sheetContext) {
    Navigator.pop(sheetContext);
    AppNavigator.pushRoute(
      context,
      MaterialPageRoute(builder: (_) => const OfficeShiftingBidsScreen()),
    );
  }
}

class _SurveyTypeCard extends StatelessWidget {
  const _SurveyTypeCard({
    required this.image,
    required this.imageSize,
    required this.title,
    required this.subtitle,
    required this.tags,
    required this.selected,
    required this.onTap,
    this.badge,
  });
  final String image;
  final Size imageSize;
  final String title;
  final String? badge;
  final String subtitle;
  final List<String> tags;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: Stack(
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 156),
          padding: const EdgeInsets.fromLTRB(8, 16, 8, 10),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFF5F7FE) : const Color(0xFFF8F8F8),
            border: Border.all(
              color: selected ? officeDarkBlue : Colors.transparent,
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            children: [
              SizedBox(
                height: 60,
                child: Center(
                  child: Image.asset(
                    image,
                    width: imageSize.width,
                    height: imageSize.height,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 3,
                children: [
                  Text(title, style: officeText(10, FontWeight.w700)),
                  if (badge != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E4FF),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        badge!,
                        style: officeText(6.5, FontWeight.w400, officeDarkBlue),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                subtitle,
                maxLines: 3,
                textAlign: TextAlign.center,
                style: officeText(8, FontWeight.w400, const Color(0xFF4F4F53)),
              ),
              const SizedBox(height: 6),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 5,
                runSpacing: 4,
                children: tags
                    .map(
                      (e) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE2E4FF),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          e,
                          maxLines: 1,
                          style: officeText(7, FontWeight.w400, officeDarkBlue),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
        if (selected)
          const Positioned(top: 7, right: 7, child: _SelectedCheck()),
      ],
    ),
  );
}

class _SelectedCheck extends StatelessWidget {
  const _SelectedCheck();

  @override
  Widget build(BuildContext context) => Container(
    width: 17,
    height: 17,
    decoration: const BoxDecoration(color: officeBlue, shape: BoxShape.circle),
    child: const Icon(Icons.check, color: Colors.white, size: 11),
  );
}

class _BenefitDivider extends StatelessWidget {
  const _BenefitDivider();

  @override
  Widget build(BuildContext context) => const VerticalDivider(
    width: 1,
    thickness: 1,
    indent: 6,
    endIndent: 6,
    color: Color(0xFFEDEDED),
  );
}

class _SurveyBenefit extends StatelessWidget {
  const _SurveyBenefit({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: const BoxDecoration(
            color: Color(0xFFEFF1FD),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 15, color: officeDarkBlue),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          textAlign: TextAlign.center,
          style: officeText(8, FontWeight.w400),
        ),
      ],
    ),
  );
}

class _BookingChoice extends StatelessWidget {
  const _BookingChoice({
    required this.image,
    required this.title,
    required this.subtitle,
    required this.tags,
    required this.onTap,
    this.badge,
    this.selected = false,
  });
  final String image;
  final String title;
  final String? badge;
  final String subtitle;
  final List<String> tags;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(10),
    child: Stack(
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 75),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFF5F7FE) : const Color(0xFFF8F8F8),
            border: Border.all(
              color: selected ? officeDarkBlue : Colors.transparent,
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 70,
                height: 40,
                child: Image.asset(image, fit: BoxFit.contain),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(title, style: officeText(10, FontWeight.w700)),
                        if (badge != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 3,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE2E4FF),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              badge!,
                              style: officeText(
                                6.5,
                                FontWeight.w400,
                                officeDarkBlue,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: officeText(
                        8,
                        FontWeight.w400,
                        const Color(0xFF4F4F53),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      children: tags
                          .map(
                            (tag) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE2E4FF),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                tag,
                                style: officeText(
                                  8,
                                  FontWeight.w400,
                                  officeDarkBlue,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (selected)
          const Positioned(top: 7, right: 7, child: _SelectedCheck()),
      ],
    ),
  );
}
