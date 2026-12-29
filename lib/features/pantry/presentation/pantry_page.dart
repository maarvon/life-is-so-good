import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:opennutritracker/core/presentation/widgets/app_card.dart';
import 'package:opennutritracker/core/presentation/widgets/empty_hint.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/energy_display.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/core/utils/navigation_options.dart';
import 'package:opennutritracker/features/pantry/data/pantry_repository.dart';
import 'package:opennutritracker/features/pantry/domain/dish_book.dart';
import 'package:opennutritracker/features/pantry/domain/pantry_text.dart';
import 'package:opennutritracker/features/pantry/presentation/bloc/pantry_bloc.dart';
import 'package:opennutritracker/features/pantry/presentation/widgets/dish_actions.dart';
import 'package:opennutritracker/generated/l10n.dart';

AppPalette _palette(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? AppPalette.dark
    : AppPalette.light;

/// What is at home, and what to cook with it.
class PantryPage extends StatefulWidget {
  const PantryPage({super.key});

  @override
  State<PantryPage> createState() => _PantryPageState();
}

class _PantryPageState extends State<PantryPage> {
  final _bloc = locator<PantryBloc>();

  @override
  void initState() {
    super.initState();
    _bloc.add(const PantryLoadRequested());
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final palette = _palette(context);
    final textTheme = Theme.of(context).textTheme;
    return BlocBuilder<PantryBloc, PantryState>(
      bloc: _bloc,
      builder: (context, state) {
        if (state.book == null) {
          return const Center(child: CircularProgressIndicator());
        }
        // A heading number, or an idea.
        final rows = <Object>[
          for (final MapEntry(key: missing, value: ideas)
              in state.ideas
                  .groupListsBy((idea) => idea.missing.length)
                  .entries) ...[missing, ...ideas],
        ];
        return CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                Dimens.spacing16,
                Dimens.spacing16,
                Dimens.spacing16,
                0,
              ),
              sliver: SliverToBoxAdapter(child: _PantryCard(state: state)),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Dimens.spacing20,
                  Dimens.spacing24,
                  Dimens.spacing20,
                  Dimens.spacing8,
                ),
                child: Text(
                  s.pantryIdeasTitle,
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: palette.textStrong,
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(child: _Filters(selected: state.filter)),
            if (rows.isEmpty)
              SliverToBoxAdapter(
                child: EmptyHint(
                  icon: state.filter == PantryFilter.favourites
                      ? Icons.favorite_border_rounded
                      : Icons.kitchen_outlined,
                  title: state.filter == PantryFilter.favourites
                      ? s.pantryNoFavouritesHint
                      : state.items.isEmpty
                      ? s.pantryEmptyHint
                      : s.pantryNoIdeasHint,
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Dimens.spacing16,
                ),
                sliver: SliverList.builder(
                  itemCount: rows.length,
                  itemBuilder: (context, index) => switch (rows[index]) {
                    final DishIdea idea => Padding(
                      padding: const EdgeInsets.only(bottom: Dimens.spacing12),
                      child: _IdeaCard(
                        idea: idea,
                        isFavourite: state.favourites.contains(idea.id),
                      ),
                    ),
                    final missing => Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Dimens.spacing4,
                        Dimens.spacing12,
                        Dimens.spacing4,
                        Dimens.spacing8,
                      ),
                      child: Text(
                        missing == 0
                            ? s.pantryReadyTitle
                            : s.pantryMissingCountTitle(missing as int),
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: palette.textStrong,
                        ),
                      ),
                    ),
                  },
                ),
              ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Dimens.spacing20,
                  Dimens.spacing8,
                  Dimens.spacing20,
                  48,
                ),
                child: Text(
                  s.pantryBasicsNote,
                  style: textTheme.bodySmall?.copyWith(
                    color: palette.textMuted,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PantryCard extends StatefulWidget {
  final PantryState state;

  const _PantryCard({required this.state});

  @override
  State<_PantryCard> createState() => _PantryCardState();
}

class _PantryCardState extends State<_PantryCard> {
  /// More than this and the ideas would start below the screen.
  static const _shownAtFirst = 6;

  final _input = TextEditingController();
  bool _showAll = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _add() {
    final text = _input.text;
    if (text.trim().isEmpty) return;
    if (parsePantryText(text).isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(S.of(context).pantryNothingReadLabel)),
      );
      return;
    }
    locator<PantryBloc>().add(PantryTextAdded(text));
    _input.clear();
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final palette = _palette(context);
    final textTheme = Theme.of(context).textTheme;
    final book = widget.state.book!;
    int group(PantryItem item) =>
        book.ingredientFor(item.name)?.group.index ?? PantryGroup.values.length;
    final items = widget.state.items.sortedBy<num>(group);
    final shown = _showAll ? items : items.take(_shownAtFirst);
    return AppCard(
      padding: const EdgeInsets.all(Dimens.spacing16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.pantryHaveTitle,
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: palette.textStrong,
            ),
          ),
          const SizedBox(height: Dimens.spacing12),
          Semantics(
            identifier: 'pantry-input',
            child: TextField(
              controller: _input,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: s.pantryInputHint,
                hintMaxLines: 3,
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          const SizedBox(height: Dimens.spacing8),
          Wrap(
            children: [
              Semantics(
                identifier: 'pantry-add',
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Dimens.spacing16,
                    ),
                  ),
                  onPressed: _add,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(s.pantryAddLabel),
                ),
              ),
              Semantics(
                identifier: 'pantry-pick',
                child: TextButton.icon(
                  onPressed: () => _showPickSheet(context),
                  icon: const Icon(Icons.checklist_rounded),
                  label: Text(s.pantryPickLabel),
                ),
              ),
            ],
          ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: Dimens.spacing8),
            Wrap(
              spacing: Dimens.spacing8,
              children: [
                for (final item in shown)
                  Semantics(
                    identifier: 'pantry-item-${item.key}',
                    child: InputChip(
                      label: Text(
                        [item.name, ?item.amount].join(' · '),
                        overflow: TextOverflow.ellipsis,
                      ),
                      deleteButtonTooltipMessage: s.pantryRemoveLabel,
                      onPressed: () => _showAmountDialog(
                        context,
                        item,
                        isKnown: book.ingredientFor(item.name) != null,
                      ),
                      onDeleted: () =>
                          locator<PantryBloc>().add(PantryItemRemoved(item)),
                    ),
                  ),
              ],
            ),
            if (items.length > _shownAtFirst)
              Semantics(
                identifier: 'pantry-show-all',
                child: TextButton(
                  onPressed: () => setState(() => _showAll = !_showAll),
                  child: Text(
                    _showAll
                        ? s.pantryShowLessLabel
                        : s.pantryShowAllLabel(items.length),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _Filters extends StatelessWidget {
  final PantryFilter selected;

  const _Filters({required this.selected});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: Dimens.spacing16),
      child: Row(
        children: [
          for (final (filter, label) in [
            (PantryFilter.all, s.pantryFilterAll),
            (PantryFilter.favourites, s.pantryFilterFavourites),
            (PantryFilter.breakfast, s.breakfastLabel),
            (PantryFilter.lunch, s.lunchLabel),
            (PantryFilter.dinner, s.dinnerLabel),
            (PantryFilter.snack, s.pantrySnackLabel),
          ])
            Padding(
              padding: const EdgeInsets.only(right: Dimens.spacing8),
              child: Semantics(
                identifier: 'pantry-filter-${filter.name}',
                child: ChoiceChip(
                  label: Text(label),
                  selected: filter == selected,
                  onSelected: (_) =>
                      locator<PantryBloc>().add(PantryFilterChanged(filter)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _IdeaCard extends StatelessWidget {
  final DishIdea idea;
  final bool isFavourite;

  const _IdeaCard({required this.idea, required this.isFavourite});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final palette = _palette(context);
    final textTheme = Theme.of(context).textTheme;
    final accent = Theme.of(context).colorScheme.primary;
    final missing = idea.missing;
    return AppCard(
      child: Semantics(
        identifier: 'dish-${idea.id}',
        child: InkWell(
          onTap: () => Navigator.of(
            context,
          ).pushNamed(NavigationOptions.dishIdeaRoute, arguments: idea.id),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              Dimens.spacing16,
              Dimens.spacing8,
              Dimens.spacing8,
              Dimens.spacing8,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        idea.name,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: palette.textStrong,
                        ),
                      ),
                    ),
                    DishFavouriteButton(
                      ideaId: idea.id,
                      isFavourite: isFavourite,
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(right: Dimens.spacing8),
                  child: Text(
                    dishSummary(
                      context,
                      idea,
                      EnergyDisplay.formatWithUnit(context, idea.kcal),
                    ),
                    style: textTheme.bodySmall?.copyWith(
                      color: palette.textMuted,
                    ),
                  ),
                ),
                if (missing.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(
                      top: Dimens.spacing4,
                      right: Dimens.spacing8,
                    ),
                    child: Text(
                      s.dishMissingList(
                        missing
                            .map((item) => item.ingredient.inSentence)
                            .join(', '),
                      ),
                      style: textTheme.bodyMedium?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Semantics(
                    identifier: 'dish-ate-${idea.id}',
                    child: TextButton.icon(
                      onPressed: () => showDishAteSheet(context, idea),
                      icon: const Icon(Icons.restaurant_rounded, size: 18),
                      label: Text(s.dishAteLabel),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _showAmountDialog(
  BuildContext context,
  PantryItem item, {
  required bool isKnown,
}) => showDialog<void>(
  context: context,
  builder: (_) => _AmountDialog(item: item, isKnown: isKnown),
);

class _AmountDialog extends StatefulWidget {
  final PantryItem item;
  final bool isKnown;

  const _AmountDialog({required this.item, required this.isKnown});

  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  late final _amount = TextEditingController(text: widget.item.amount);

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    void close(PantryEvent event) {
      locator<PantryBloc>().add(event);
      Navigator.of(context).pop();
    }

    return AlertDialog(
      title: Text(widget.item.name),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            identifier: 'pantry-amount',
            child: TextField(
              controller: _amount,
              maxLength: 30,
              decoration: InputDecoration(labelText: s.pantryAmountLabel),
            ),
          ),
          if (!widget.isKnown) Text(s.pantryUnknownHint),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => close(PantryItemRemoved(widget.item)),
          child: Text(s.pantryRemoveLabel),
        ),
        FilledButton(
          onPressed: () {
            final amount = _amount.text.trim();
            close(
              PantryAmountChanged(widget.item, amount.isEmpty ? null : amount),
            );
          },
          child: Text(s.pantrySaveLabel),
        ),
      ],
    );
  }
}

Future<void> _showPickSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => const _PickSheet(),
);

/// Every food the recipes use, to tick off instead of writing.
class _PickSheet extends StatelessWidget {
  const _PickSheet();

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return BlocBuilder<PantryBloc, PantryState>(
      bloc: locator<PantryBloc>(),
      builder: (context, state) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(Dimens.spacing16),
              children: [
                for (final MapEntry(value: ingredients)
                    in state.book!.ingredients
                        .where((ingredient) => !ingredient.isBasic)
                        .groupListsBy((ingredient) => ingredient.group)
                        .entries) ...[
                  Wrap(
                    spacing: Dimens.spacing8,
                    children: [
                      for (final ingredient in ingredients)
                        Semantics(
                          identifier: 'pantry-pick-${ingredient.id}',
                          child: FilterChip(
                            label: Text(ingredient.name),
                            selected: state.atHome.contains(ingredient.id),
                            onSelected: (selected) =>
                                _toggle(state, ingredient, selected),
                          ),
                        ),
                    ],
                  ),
                  const Divider(),
                ],
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(Dimens.spacing12),
              child: SizedBox(
                width: double.infinity,
                child: Semantics(
                  identifier: 'pantry-pick-done',
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(s.pantryDone),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _toggle(PantryState state, PantryIngredient ingredient, bool selected) {
    final bloc = locator<PantryBloc>();
    if (selected) {
      bloc.add(PantryItemAdded(PantryItem(name: ingredient.name)));
      return;
    }
    // Under whatever names it was written.
    for (final item in state.items) {
      if (state.book!.ingredientFor(item.name) == ingredient) {
        bloc.add(PantryItemRemoved(item));
      }
    }
  }
}
