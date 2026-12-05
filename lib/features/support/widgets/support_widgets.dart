import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/common_images.dart';
import '../../../routes/app_navigator.dart';
import '../screens/support_chat_screen.dart';

/// Help & Support design tokens (Figma "Help & Support", iPhone 17 134–137).
const supportBlue = Color(0xFF1648FF);
const supportBlueDark = Color(0xFF262AC1);
const supportIconTint = Color(0xFF2563EB);
const supportIconBackground = Color(0xFFEFF3FF);
const supportCardBorder = Color(0xFFF0F0F0);
const supportMuted = Color(0xFF6B6F76);
const supportTitle = Color(0xFF1F1F1F);

TextStyle supportText(
  double size,
  FontWeight weight, [
  Color color = supportTitle,
]) => TextStyle(
  fontFamily: Fonts.fontFamily,
  fontSize: Fonts.sizeFor(size, weight),
  fontWeight: weight,
  color: color,
  height: 1.3,
);

/// Snackbar text in the app's common font and size.
Widget supportSnackText(String text) =>
    Text(text, style: supportText(12, FontWeight.w400, Colors.white));

/// Text for Retry-style buttons in the app's common font and size.
Widget supportButtonText(String text) =>
    Text(text, style: supportText(12, FontWeight.w600, colorsecondary));

/// Search field decoration shared by Help & Support and FAQs: icon, hint and
/// typed text use the common font/size and sit on one line.
InputDecoration supportSearchDecoration({
  required String hint,
  Widget? suffix,
}) => InputDecoration(
  isDense: true,
  hintText: hint,
  hintStyle: supportText(12, FontWeight.w400, supportMuted),
  border: InputBorder.none,
  contentPadding: const EdgeInsets.symmetric(vertical: 16),
  prefixIcon: const Padding(
    padding: EdgeInsets.only(right: 10),
    child: SupportImage(CommonImages.search_icon, color: supportTitle),
  ),
  prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
  suffixIcon: suffix,
);

/// Snackbar for support actions whose backend does not exist yet.
void showSupportComingSoon(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: supportSnackText('support_coming_soon'.tr()),
        behavior: SnackBarBehavior.floating,
      ),
    );
}

/// White rounded surface used for every support card.
class SupportCard extends StatelessWidget {
  const SupportCard({
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.onTap,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: const BorderSide(color: supportCardBorder),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// `CommonImages` artwork that already carries its own colours; every other
/// support image is a single-colour glyph tinted [supportIconTint].
const supportFullColourImages = {
  CommonImages.ticket,
  CommonImages.bookingsOrders,
  CommonImages.paymentWallet,
  CommonImages.vehicleDocuments,
  CommonImages.damageClaim,
  CommonImages.others,
  CommonImages.rupees,
  CommonImages.support_services,
  CommonImages.On_time_Delivery,
  CommonImages.packing_icon,
  CommonImages.epod,
  CommonImages.vehicleMiniTruck,
  CommonImages.vehicleBike,
  CommonImages.vehiclePickupTruck,
  CommonImages.vehicleCycle,
};

/// A `CommonImages` asset in support colours: single-colour glyphs are tinted
/// [color] (support blue by default); full-colour artwork is drawn as is.
class SupportImage extends StatelessWidget {
  const SupportImage(this.asset, {this.size = 20, this.color, super.key});

  final String asset;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Image.asset(
    asset,
    width: size,
    height: size,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.high,
    color: supportFullColourImages.contains(asset)
        ? null
        : color ?? supportIconTint,
    errorBuilder: (_, _, _) => SizedBox.square(dimension: size),
  );
}

/// Round image chip (blue glyph on a pale blue fill).
class SupportIconBadge extends StatelessWidget {
  const SupportIconBadge(this.image, {this.size = 32, super.key});

  /// `CommonImages` asset path.
  final String image;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: supportIconBackground,
      borderRadius: BorderRadius.circular(size / 2),
    ),
    alignment: Alignment.center,
    child: SupportImage(image, size: size * 0.56),
  );
}

/// Blue gradient hero card: title, subtitle, optional "Chat with Support"
/// pill and an illustration on the right.
///
/// [image] is a `CommonImages` asset drawn in a soft circle (single-colour
/// glyphs are tinted to suit the banner). Swap in the exported Figma
/// illustrations once they are added to `CommonImages`.
class SupportBanner extends StatelessWidget {
  const SupportBanner({
    required this.title,
    required this.subtitle,
    required this.image,
    this.showChatButton = true,
    this.light = false,
    this.backgroundImage,
    super.key,
  });

  final String title;
  final String subtitle;
  final String image;
  final bool showChatButton;

  /// Pale variant (category and Raise Query banners) with dark text.
  final bool light;

  /// Full-bleed artwork (the Help & Support hub's headset banner). The text
  /// sits on its left; [image] is not drawn then.
  final String? backgroundImage;

  @override
  Widget build(BuildContext context) {
    final foreground = light ? supportTitle : Colors.white;
    final muted = light ? supportMuted : Colors.white.withValues(alpha: 0.85);
    final background = backgroundImage;
    if (background != null) {
      // Banner artwork keeps its 690 x 262 shape, and grows taller only when
      // the text needs more room, so nothing can overflow.
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: LayoutBuilder(
          builder: (context, constraints) => ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxWidth * 262 / 690,
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Image.asset(
                    background,
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                    filterQuality: FilterQuality.high,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 0, 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: 0.58,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: light ? 2 : 1,
                            overflow: TextOverflow.ellipsis,
                            style: supportText(
                              light ? 22 : 26,
                              FontWeight.w700,
                              foreground,
                            ).copyWith(height: 1.1),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            subtitle,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: supportText(10, FontWeight.w400, muted),
                          ),
                          if (showChatButton) ...[
                            const SizedBox(height: 10),
                            _ChatPill(light: light),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Container(
      // Grows with the text (app-wide font sizes can change) from the
      // design's 112 px.
      constraints: const BoxConstraints(minHeight: 112),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: light
              ? const [Color(0xFFF3F6FF), Color(0xFFD9E2FF)]
              : const [supportBlue, supportBlueDark],
        ),
      ),
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Row(
        children: [
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Wraps like the design ("How Can We / Assist You?").
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: supportText(
                    20,
                    FontWeight.w700,
                    foreground,
                  ).copyWith(height: 1.1),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: supportText(10, FontWeight.w400, muted),
                ),
                if (showChatButton) ...[
                  const SizedBox(height: 8),
                  _ChatPill(light: light),
                ],
              ],
            ),
          ),
          Expanded(
            flex: 4,
            child: Center(
              child: Container(
                width: 76,
                height: 76,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: light
                      ? Colors.white.withValues(alpha: 0.8)
                      : Colors.white.withValues(alpha: 0.18),
                ),
                child: SupportImage(
                  image,
                  size: 48,
                  color: light ? supportBlue : Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatPill extends StatelessWidget {
  const _ChatPill({required this.light});

  final bool light;

  @override
  Widget build(BuildContext context) => Material(
    color: light ? supportBlue : Colors.white,
    borderRadius: BorderRadius.circular(4),
    child: InkWell(
      key: const ValueKey('support-chat-button'),
      borderRadius: BorderRadius.circular(4),
      onTap: () => AppNavigator.pushRoute(
        context,
        MaterialPageRoute(builder: (_) => const SupportHelpChatScreen()),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'support_chat'.tr(),
              style: supportText(
                9,
                FontWeight.w500,
                light ? Colors.white : supportBlue,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right,
              size: 14,
              color: light ? Colors.white : supportBlue,
            ),
          ],
        ),
      ),
    ),
  );
}

/// Icon + title + subtitle + chevron row (issue lists, tickets, FAQs).
class SupportListTile extends StatelessWidget {
  const SupportListTile({
    required this.image,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailingLabel,
    super.key,
  });

  /// `CommonImages` asset.
  final String image;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? trailingLabel;

  @override
  Widget build(BuildContext context) => SupportCard(
    onTap: onTap,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    child: Row(
      children: [
        SupportIconBadge(image),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: supportText(12, FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: supportText(10, FontWeight.w400, supportMuted),
              ),
            ],
          ),
        ),
        if (trailingLabel != null) ...[
          const SizedBox(width: 6),
          Text(
            trailingLabel!,
            style: supportText(10, FontWeight.w500, supportIconTint),
          ),
        ],
        const SizedBox(width: 4),
        const Icon(Icons.chevron_right, size: 20, color: supportTitle),
      ],
    ),
  );
}

/// Full-width gradient CTA with a loading state.
class SupportPrimaryButton extends StatelessWidget {
  const SupportPrimaryButton({
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: isLoading ? null : onPressed,
      borderRadius: BorderRadius.circular(8),
      child: Ink(
        height: 45,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [supportBlue, supportBlueDark],
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: isLoading
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  label,
                  style: supportText(14, FontWeight.w700, colorWhite),
                ),
        ),
      ),
    ),
  );
}

/// Full-width outlined secondary CTA.
class SupportOutlinedButton extends StatelessWidget {
  const SupportOutlinedButton({
    required this.label,
    required this.onPressed,
    this.textColor = supportBlue,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;

  /// Label colour; Request Submitted uses dark text (design 137).
  final Color textColor;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 45,
    width: double.infinity,
    child: OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: supportBlue),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Text(label, style: supportText(14, FontWeight.w500, textColor)),
    ),
  );
}
