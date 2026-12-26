import 'package:flutter/material.dart';
import 'package:foodscan/generic_lib/design_constants.dart';
import 'package:foodscan/generic_lib/widgets/smooth_card.dart';
import 'package:foodscan/l10n/app_localizations.dart';
import 'package:foodscan/pages/prices/price_currency_selector.dart';
import 'package:foodscan/resources/app_icons.dart' as icons;

/// Card that displays the currency for price adding.
class PriceCurrencyCard extends StatelessWidget {
  const PriceCurrencyCard();

  @override
  Widget build(BuildContext context) {
    final AppLocalizations appLocalizations = AppLocalizations.of(context);
    return SmoothCardWithRoundedHeader(
      title: appLocalizations.prices_currency_subtitle,
      leading: const icons.Currency(),
      contentPadding: const EdgeInsetsDirectional.symmetric(
        horizontal: SMALL_SPACE,
        vertical: MEDIUM_SPACE,
      ),
      child: PriceCurrencySelector(),
    );
  }
}
