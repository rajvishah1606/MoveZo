import 'package:movezo/routes/app_navigator.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';
import '../widgets/office_flow_widgets.dart';
import 'office_shifting_operations_screens.dart';

class OfficeShiftingBidsScreen extends StatefulWidget {
  const OfficeShiftingBidsScreen({super.key});
  @override
  State<OfficeShiftingBidsScreen> createState() =>
      _OfficeShiftingBidsScreenState();
}

class _OfficeShiftingBidsScreenState extends State<OfficeShiftingBidsScreen> {
  String filter = 'best';
  static const movers = [
    ('Raj Patel', '4.8', '₹ 12,520', 'BEST PRICE'),
    ('Shree Logistics', '4.7', '₹ 13,420', 'FASTEST'),
    ('Mehta Roadlines', '4.9', '₹ 11,560', 'TOP RATED'),
    ('Shiva Roadlines', '4.9', '₹ 15,560', 'TOP RATED'),
  ];

  List<(String, String, String, String)> get displayedMovers {
    final result = [...movers];
    if (filter == 'best') {
      result.sort((a, b) => _price(a.$3).compareTo(_price(b.$3)));
    } else if (filter == 'fast') {
      result.sort(
        (a, b) => (a.$1 == 'Shree Logistics' ? 0 : 1).compareTo(
          b.$1 == 'Shree Logistics' ? 0 : 1,
        ),
      );
    } else {
      result.sort((a, b) => double.parse(b.$2).compareTo(double.parse(a.$2)));
    }
    return result;
  }

  int _price(String value) =>
      int.parse(value.replaceAll(RegExp(r'[^0-9]'), ''));

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: colorbackground,
    appBar: const OfficeFlowAppBar(title: 'Bids / Match', exitToHome: true),
    body: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          MovezoLayout.pageHorizontalPadding,
          20,
          MovezoLayout.pageHorizontalPadding,
          30,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _RouteCard(),
            const SizedBox(height: 24),
            _InstantPriceCard(),
            const SizedBox(height: 25),
            Text(
              'office_choose_best_match'.tr(),
              style: officeText(14, FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _Filter(
                  label: 'BEST PRICE',
                  value: 'best',
                  selected: filter == 'best',
                  onTap: _setFilter,
                ),
                _Filter(
                  label: 'FASTEST',
                  value: 'fast',
                  selected: filter == 'fast',
                  onTap: _setFilter,
                ),
                _Filter(
                  label: 'TOP RATED',
                  value: 'rated',
                  selected: filter == 'rated',
                  onTap: _setFilter,
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...displayedMovers.map(
              (mover) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _MoverCard(
                  data: mover,
                  onAccept: () => _accepted(context),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF05002E),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: officeBlue,
                    child: Icon(Icons.auto_awesome, color: Colors.white),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'office_auto_assign'.tr(),
                          style: officeText(12, FontWeight.w700, Colors.white),
                        ),
                        Text(
                          'office_auto_assign_subtitle'.tr(),
                          style: officeText(8, FontWeight.w400, Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 88,
                    child: FilledButton(
                      onPressed: () => _accepted(context),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('office_auto_select'.tr()),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  void _setFilter(String value) => setState(() => filter = value);
  void _accepted(BuildContext context) => AppNavigator.pushRoute(
    context,
    MaterialPageRoute(builder: (_) => const OfficeApprovalGateScreen()),
  );
}

class _RouteCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _RouteLine(color: officeBlue, text: 'Ahmedabad Warehouse'),
              const SizedBox(height: 5),
              _RouteLine(color: Colors.pinkAccent, text: 'Mumbai Delivery Hub'),
              const SizedBox(height: 14),
              Text(
                'Estimated Distance',
                style: officeText(8, FontWeight.w400, const Color(0xFF75787E)),
              ),
              Text('420 KM', style: officeText(11, FontWeight.w700)),
            ],
          ),
        ),
        Container(width: 1, height: 75, color: const Color(0xFFEFEFEF)),
        const SizedBox(width: 15),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('Pickup Truck', style: officeText(10, FontWeight.w700)),
            Text(
              'Up to 1500 kg',
              style: officeText(8, FontWeight.w400, const Color(0xFF75787E)),
            ),
            const SizedBox(height: 8),
            const Icon(Icons.local_shipping, size: 42),
          ],
        ),
      ],
    ),
  );
}

class _RouteLine extends StatelessWidget {
  const _RouteLine({required this.color, required this.text});
  final Color color;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 5,
        height: 5,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 9),
      Expanded(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: officeText(10, FontWeight.w700),
        ),
      ),
    ],
  );
}

class _InstantPriceCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        Container(
          width: 75,
          height: 45,
          decoration: BoxDecoration(
            color: const Color(0xFFEFF2FF),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.local_shipping, color: officeBlue, size: 35),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'office_instant_price'.tr(),
                style: officeText(10, FontWeight.w700),
              ),
              Text(
                'office_instant_price_subtitle'.tr(),
                style: officeText(8, FontWeight.w400, const Color(0xFF75787E)),
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('₹ 11,520', style: officeText(17, FontWeight.w700)),
            Text('Est. ~1 hr 20 min', style: officeText(7, FontWeight.w400)),
          ],
        ),
      ],
    ),
  );
}

class _Filter extends StatelessWidget {
  const _Filter({
    required this.label,
    required this.value,
    required this.selected,
    required this.onTap,
  });
  final String label, value;
  final bool selected;
  final ValueChanged<String> onTap;
  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      onTap: () => onTap(value),
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF111111) : Colors.white,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: officeText(
            9,
            FontWeight.w700,
            selected ? Colors.white : const Color(0xFF1F1F1F),
          ),
        ),
      ),
    ),
  );
}

class _MoverCard extends StatelessWidget {
  const _MoverCard({required this.data, required this.onAccept});
  final (String, String, String, String) data;
  final VoidCallback onAccept;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        CircleAvatar(
          radius: 25,
          backgroundColor: const Color(0xFFEFF2FF),
          child: Text(
            data.$1.substring(0, 1),
            style: officeText(18, FontWeight.w700, officeBlue),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      data.$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: officeText(11, FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      color: const Color(0xFFE5E7FF),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          data.$4,
                          style: officeText(6, FontWeight.w700, officeBlue),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                '⭐ ${data.$2} (240 Trips)',
                style: officeText(8, FontWeight.w400),
              ),
              const SizedBox(height: 4),
              Text(
                'Pickup Truck • Up to 1500 kg',
                style: officeText(7, FontWeight.w400, const Color(0xFF75787E)),
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(data.$3, style: officeText(14, FontWeight.w700)),
            const SizedBox(height: 8),
            SizedBox(
              height: 26,
              child: FilledButton(
                onPressed: onAccept,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  textStyle: officeText(8, FontWeight.w700),
                ),
                child: Text('office_accept_bid'.tr()),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
