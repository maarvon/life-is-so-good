import 'package:flutter/material.dart';
import 'package:logging/logging.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/features/add_meal/presentation/add_meal_type.dart';
import 'package:opennutritracker/features/diary/presentation/bloc/calendar_day_bloc.dart';
import 'package:opennutritracker/features/diary/presentation/bloc/diary_bloc.dart';
import 'package:opennutritracker/features/home/presentation/bloc/home_bloc.dart';
import 'package:opennutritracker/features/meal_detail/presentation/bloc/meal_detail_bloc.dart';
import 'package:opennutritracker/features/pantry/domain/dish_book.dart';
import 'package:opennutritracker/features/pantry/presentation/bloc/pantry_bloc.dart';
import 'package:opennutritracker/generated/l10n.dart';

class DishFavouriteButton extends StatelessWidget {
  final String ideaId;
  final bool isFavourite;

  const DishFavouriteButton({
    super.key,
    required this.ideaId,
    required this.isFavourite,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Semantics(
      identifier: 'dish-favourite-$ideaId',
      child: IconButton(
        tooltip: isFavourite ? s.dishFavouriteRemove : s.dishFavouriteAdd,
        color: Theme.of(context).colorScheme.primary,
        icon: Icon(
          isFavourite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        ),
        onPressed: () => locator<PantryBloc>().add(
          PantryDishStarred(ideaId, favourite: !isFavourite),
        ),
      ),
    );
  }
}

/// "I had this for breakfast", lunch, dinner or as a snack. One tap logs a
/// portion.
class DishAteButtons extends StatefulWidget {
  final DishIdea idea;

  /// Called once it is logged, before the confirmation shows.
  final VoidCallback? onLogged;

  const DishAteButtons({super.key, required this.idea, this.onLogged});

  @override
  State<DishAteButtons> createState() => _DishAteButtonsState();
}

class _DishAteButtonsState extends State<DishAteButtons> {
  static final _log = Logger('DishAteButtons');

  bool _isLogging = false;

  Future<void> _logAs(DishMeal meal) async {
    // The write waits for a lock, and a second tap would log it twice.
    if (_isLogging) return;
    setState(() => _isLogging = true);
    final s = S.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final now = DateTime.now();
    final type = intakeTypeOf(meal, now);
    final typeName = AddMealExtension.fromIntakeTypeEntity(
      type,
    ).getTypeName(context);
    var message = s.dishLoggedLabel(typeName);
    try {
      await locator<MealDetailBloc>().addIntake(
        context,
        'g',
        widget.idea.portionGrams.toStringAsFixed(1),
        type,
        widget.idea.meal,
        now,
      );
      locator<HomeBloc>().add(const LoadItemsEvent());
      locator<DiaryBloc>().add(const LoadDiaryYearEvent());
      locator<CalendarDayBloc>().add(const RefreshCalendarDayEvent());
      if (mounted) widget.onLogged?.call();
    } catch (error, stackTrace) {
      _log.warning('Could not log a dish', error, stackTrace);
      message = s.dishLogFailedLabel;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    if (mounted) setState(() => _isLogging = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Wrap(
      spacing: Dimens.spacing8,
      runSpacing: Dimens.spacing4,
      children: [
        for (final (meal, label, icon) in [
          (
            DishMeal.breakfast,
            s.dishAteBreakfast,
            Icons.bakery_dining_outlined,
          ),
          (DishMeal.lunch, s.dishAteLunch, Icons.lunch_dining_outlined),
          (DishMeal.dinner, s.dishAteDinner, Icons.dinner_dining_outlined),
          (DishMeal.snack, s.dishAteSnack, Icons.cookie_outlined),
        ])
          Semantics(
            identifier: 'dish-ate-${meal.name}',
            child: FilledButton.tonalIcon(
              onPressed: _isLogging ? null : () => _logAs(meal),
              icon: Icon(icon),
              label: Text(label),
            ),
          ),
      ],
    );
  }
}

Future<void> showDishAteSheet(BuildContext context, DishIdea idea) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Dimens.spacing20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                S.of(sheetContext).dishAteQuestion,
                style: Theme.of(
                  sheetContext,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: Dimens.spacing4),
              Text(idea.name),
              const SizedBox(height: Dimens.spacing16),
              DishAteButtons(
                idea: idea,
                onLogged: () => Navigator.of(sheetContext).pop(),
              ),
            ],
          ),
        ),
      ),
    );

/// "20 min · 450 kcal · 30 g proteínas · 9 g fibra".
String dishSummary(BuildContext context, DishIdea idea, String energy) {
  final s = S.of(context);
  return [
    s.dishMinutesLabel(idea.minutes),
    energy,
    '${idea.protein.round()} g ${s.proteinLabel}',
    '${idea.fibre.round()} g ${s.fiberLabel}',
  ].join(' · ');
}
