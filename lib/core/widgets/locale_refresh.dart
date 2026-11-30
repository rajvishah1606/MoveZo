import 'package:flutter/widgets.dart';

/// Redraws every open screen as soon as the app language changes.
///
/// `'key'.tr()` does not subscribe a widget to the language, so `const`
/// widgets, other dashboard tabs and screens lower in the route stack would
/// keep the old text. This marks everything below it for rebuild without
/// recreating it, so the route stack, form text and scroll positions stay.
///
/// Must be below `Localizations` (for example in `MaterialApp.builder`), whose
/// locale changes only after the new translations have loaded.
class LocaleRefresh extends StatefulWidget {
  const LocaleRefresh({super.key, required this.child});

  final Widget child;

  @override
  State<LocaleRefresh> createState() => _LocaleRefreshState();
}

class _LocaleRefreshState extends State<LocaleRefresh> {
  Locale? _locale;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.localeOf(context);
    final changed = _locale != null && _locale != locale;
    _locale = locale;
    // After this frame: widgets cannot all be marked dirty during a build.
    if (changed) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _rebuildAll());
    }
  }

  void _rebuildAll() {
    if (!mounted) return;
    void rebuild(Element element) {
      element.markNeedsBuild();
      element.visitChildren(rebuild);
    }

    context.visitChildElements(rebuild);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
