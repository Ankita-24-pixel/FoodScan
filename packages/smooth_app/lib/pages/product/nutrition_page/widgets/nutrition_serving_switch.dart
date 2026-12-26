import 'package:flutter/material.dart';
import 'package:openfoodfacts/openfoodfacts.dart';
import 'package:provider/provider.dart';
import 'package:foodscan/generic_lib/design_constants.dart';
import 'package:foodscan/helpers/color_extension.dart';
import 'package:foodscan/l10n/app_localizations.dart';
import 'package:foodscan/pages/product/nutrition_page/widgets/nutrition_container_helper.dart';
import 'package:foodscan/themes/smooth_theme_colors.dart';
import 'package:foodscan/themes/theme_provider.dart';
import 'package:foodscan/widgets/smooth_dropdown.dart';

class NutritionServingSwitch extends StatelessWidget {
  const NutritionServingSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final SmoothColorsThemeExtension extension = context
        .extension<SmoothColorsThemeExtension>();
    final AppLocalizations appLocalizations = AppLocalizations.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.lightTheme()
            ? extension.primaryMedium
            : extension.primaryUltraBlack.lighten(0.03),
        borderRadius: const BorderRadius.vertical(top: ROUNDED_RADIUS),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(
          start: LARGE_SPACE,
          end: MEDIUM_SPACE,
          top: SMALL_SPACE,
          bottom: SMALL_SPACE,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(
              child: Text(
                appLocalizations.nutrition_page_serving_type_label,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14.5,
                ),
              ),
            ),
            Consumer<NutritionContainerHelper>(
              builder:
                  (
                    BuildContext context,
                    NutritionContainerHelper nutritionContainer,
                    _,
                  ) {
                    return SmoothDropdownButton<PerSize>(
                      loading: nutritionContainer.loadingRobotoffExtraction,
                      value: nutritionContainer.perSize,
                      items: <SmoothDropdownItem<PerSize>>[
                        SmoothDropdownItem<PerSize>(
                          value: PerSize.oneHundredGrams,
                          label: appLocalizations.nutrition_page_per_100g_100ml,
                        ),
                        SmoothDropdownItem<PerSize>(
                          value: PerSize.serving,
                          label: appLocalizations.nutrition_page_per_serving,
                        ),
                      ],
                      onChanged: (final PerSize? value) {
                        if (value == null) {
                          return;
                        }

                        nutritionContainer.perSize = value;
                      },
                    );
                  },
            ),
          ],
        ),
      ),
    );
  }
}
