import 'package:flutter/material.dart';
import 'package:opennutritracker/core/domain/entity/intake_type_entity.dart';
import 'package:opennutritracker/core/presentation/widgets/app_card.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/features/add_meal/presentation/add_meal_type.dart';
import 'package:opennutritracker/generated/l10n.dart';

enum HomeMealStatus { logged, next, pending, optional }

/// Where each meal of the day stands. [loggedByMeal] is in the order of the
/// day.
///
/// One meal at most is next: the first one missing after the last one logged,
/// so a skipped breakfast does not hold up dinner. With nothing missing after
/// it, an earlier gap is next. Optional snacks are never next, and logging one
/// does not count a meal before it as skipped.
Map<IntakeTypeEntity, HomeMealStatus> homeMealStatuses(
  Map<IntakeTypeEntity, bool> loggedByMeal,
) {
  final meals = loggedByMeal.keys.where((meal) => !meal.isOptional).toList();
  final lastLogged = meals.lastIndexWhere((meal) => loggedByMeal[meal]!);
  final next = [
    ...meals.skip(lastLogged + 1),
    ...meals.take(lastLogged + 1),
  ].where((meal) => !loggedByMeal[meal]!).firstOrNull;
  return {
    for (final MapEntry(key: meal, value: logged) in loggedByMeal.entries)
      meal: logged
          ? HomeMealStatus.logged
          : meal.isOptional
          ? HomeMealStatus.optional
          : meal == next
          ? HomeMealStatus.next
          : HomeMealStatus.pending,
  };
}

/// Today's meals on Home: which are logged and which one comes next. What was
/// eaten is listed in the Diary only.
class HomeMealsCard extends StatelessWidget {
  final Map<IntakeTypeEntity, bool> loggedByMeal;
  final void Function(IntakeTypeEntity meal) onLogMeal;
  final VoidCallback onOpenDiary;

  const HomeMealsCard({
    super.key,
    required this.loggedByMeal,
    required this.onLogMeal,
    required this.onOpenDiary,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final palette = _palette(context);
    final textTheme = Theme.of(context).textTheme;
    final statuses = homeMealStatuses(loggedByMeal);
    final allLogged = !statuses.values.any(
      (status) =>
          status == HomeMealStatus.next || status == HomeMealStatus.pending,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Dimens.spacing16,
        Dimens.spacing12,
        Dimens.spacing16,
        Dimens.spacing4,
      ),
      child: AppCard(
        padding: const EdgeInsets.all(Dimens.spacing8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              identifier: 'home-meals-open-diary',
              child: InkWell(
                borderRadius: Dimens.borderRadiusS,
                onTap: onOpenDiary,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.only(left: Dimens.spacing8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.homeMealsTodayLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: palette.textStrong,
                            ),
                          ),
                        ),
                        const SizedBox(width: Dimens.spacing8),
                        Text(
                          allLogged ? s.homeMealsAllLoggedLabel : s.diaryLabel,
                          style: textTheme.labelLarge?.copyWith(
                            color: palette.textMuted,
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: palette.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            for (final MapEntry(key: meal, value: status) in statuses.entries)
              _MealRow(
                meal: meal,
                status: status,
                onTap: status == HomeMealStatus.logged
                    ? onOpenDiary
                    : () => onLogMeal(meal),
              ),
          ],
        ),
      ),
    );
  }
}

class _MealRow extends StatelessWidget {
  final IntakeTypeEntity meal;
  final HomeMealStatus status;
  final VoidCallback onTap;

  const _MealRow({
    required this.meal,
    required this.status,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final palette = _palette(context);
    final textTheme = Theme.of(context).textTheme;
    final accent = Theme.of(context).colorScheme.primary;
    final isNext = status == HomeMealStatus.next;
    final isLogged = status == HomeMealStatus.logged;
    final statusLabel = switch (status) {
      HomeMealStatus.logged => s.homeMealLoggedLabel,
      HomeMealStatus.next => s.homeMealNextLabel,
      HomeMealStatus.pending => s.homeMealPendingLabel,
      HomeMealStatus.optional => s.homeMealOptionalLabel,
    };
    return Semantics(
      identifier: 'home-meal-${meal.name}',
      button: true,
      child: Material(
        color: isNext ? palette.surfaceMuted : Colors.transparent,
        borderRadius: Dimens.borderRadiusS,
        child: InkWell(
          borderRadius: Dimens.borderRadiusS,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Dimens.spacing8,
                vertical: Dimens.spacing4,
              ),
              child: Row(
                children: [
                  Icon(
                    meal.getIconData(),
                    color: isNext || isLogged ? accent : palette.textMuted,
                  ),
                  const SizedBox(width: Dimens.spacing12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AddMealExtension.fromIntakeTypeEntity(
                            meal,
                          ).getTypeName(context),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodyLarge?.copyWith(
                            color: palette.textStrong,
                            fontWeight: isNext ? FontWeight.w700 : null,
                          ),
                        ),
                        Text(
                          statusLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: isNext ? accent : palette.textMuted,
                            fontWeight: isNext ? FontWeight.w700 : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: Dimens.spacing8),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isLogged
                          ? palette.fill
                          : isNext
                          ? accent
                          : null,
                      border: isLogged || isNext
                          ? null
                          : Border.all(color: palette.border, width: 1.5),
                    ),
                    child: Icon(
                      isLogged ? Icons.check_rounded : Icons.add_rounded,
                      size: 20,
                      color: isLogged
                          ? palette.onFill
                          : isNext
                          ? Theme.of(context).colorScheme.onPrimary
                          : palette.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

AppPalette _palette(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? AppPalette.dark
    : AppPalette.light;
