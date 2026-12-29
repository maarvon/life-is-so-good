import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:opennutritracker/core/presentation/widgets/app_card.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/energy_display.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/features/pantry/domain/dish_book.dart';
import 'package:opennutritracker/features/pantry/presentation/bloc/pantry_bloc.dart';
import 'package:opennutritracker/features/pantry/presentation/widgets/dish_actions.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// One dish: what goes in, what is missing and how to make it. The route's
/// argument is the [DishIdea.id].
class DishIdeaScreen extends StatelessWidget {
  const DishIdeaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final id = ModalRoute.of(context)!.settings.arguments as String;
    return BlocBuilder<PantryBloc, PantryState>(
      bloc: locator<PantryBloc>(),
      builder: (context, state) {
        final idea = state.book?.idea(id, state.atHome);
        return Scaffold(
          appBar: AppBar(
            actions: [
              DishFavouriteButton(
                ideaId: id,
                isFavourite: state.favourites.contains(id),
              ),
              const SizedBox(width: Dimens.spacing8),
            ],
          ),
          body: idea == null
              ? const Center(child: CircularProgressIndicator())
              : _DishBody(idea: idea),
        );
      },
    );
  }
}

class _DishBody extends StatelessWidget {
  final DishIdea idea;

  const _DishBody({required this.idea});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final palette = Theme.of(context).brightness == Brightness.dark
        ? AppPalette.dark
        : AppPalette.light;
    final textTheme = Theme.of(context).textTheme;
    final accent = Theme.of(context).colorScheme.primary;
    final heading = textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
      color: palette.textStrong,
    );
    final muted = textTheme.bodyMedium?.copyWith(color: palette.textMuted);
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          Dimens.spacing16,
          0,
          Dimens.spacing16,
          Dimens.spacing32,
        ),
        children: [
          Text(
            idea.name,
            style: textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: palette.textStrong,
            ),
          ),
          const SizedBox(height: Dimens.spacing8),
          Text(
            dishSummary(
              context,
              idea,
              EnergyDisplay.formatWithUnit(context, idea.kcal),
            ),
            style: muted,
          ),
          if (idea.note case final note?) Text(note, style: muted),
          const SizedBox(height: Dimens.spacing16),
          AppCard(
            padding: const EdgeInsets.all(Dimens.spacing16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.dishAteQuestion, style: heading),
                const SizedBox(height: Dimens.spacing8),
                DishAteButtons(idea: idea),
              ],
            ),
          ),
          const SizedBox(height: Dimens.spacing24),
          Text(s.dishIngredientsTitle, style: heading),
          const SizedBox(height: Dimens.spacing8),
          for (final item in idea.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Dimens.spacing4),
              child: Row(
                children: [
                  Icon(
                    item.isMissing
                        ? Icons.shopping_basket_outlined
                        : item.isAtHome || item.ingredient.isBasic
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    size: 22,
                    color: item.isMissing || item.isAtHome
                        ? accent
                        : palette.textMuted,
                  ),
                  const SizedBox(width: Dimens.spacing12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.ingredient.name,
                          style: textTheme.bodyLarge?.copyWith(
                            color: palette.textStrong,
                          ),
                        ),
                        Text(
                          [
                            item.measure,
                            if (item.isMissing) s.dishMissingLabel,
                            if (item.isOptional) s.dishOptionalLabel,
                          ].join(' · '),
                          style: muted,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: Dimens.spacing24),
          Text(s.dishStepsTitle, style: heading),
          const SizedBox(height: Dimens.spacing8),
          for (final (i, step) in idea.steps.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: Dimens.spacing12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 28,
                    child: Text(
                      '${i + 1}.',
                      style: textTheme.bodyLarge?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Expanded(child: Text(step, style: textTheme.bodyLarge)),
                ],
              ),
            ),
          const SizedBox(height: Dimens.spacing8),
          Text(s.pantryBasicsNote, style: muted),
        ],
      ),
    );
  }
}
