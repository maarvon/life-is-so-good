import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:opennutritracker/features/pantry/data/dish_book_data_source.dart';
import 'package:opennutritracker/features/pantry/data/pantry_repository.dart';
import 'package:opennutritracker/features/pantry/domain/dish_book.dart';
import 'package:opennutritracker/features/pantry/domain/pantry_text.dart';

sealed class PantryEvent {
  const PantryEvent();
}

class PantryLoadRequested extends PantryEvent {
  const PantryLoadRequested();
}

class PantryTextAdded extends PantryEvent {
  final String text;
  const PantryTextAdded(this.text);
}

class PantryItemAdded extends PantryEvent {
  final PantryItem item;
  const PantryItemAdded(this.item);
}

class PantryItemRemoved extends PantryEvent {
  final PantryItem item;
  const PantryItemRemoved(this.item);
}

class PantryAmountChanged extends PantryEvent {
  final PantryItem item;
  final String? amount;
  const PantryAmountChanged(this.item, this.amount);
}

class PantryFilterChanged extends PantryEvent {
  final PantryFilter filter;
  const PantryFilterChanged(this.filter);
}

class PantryDishStarred extends PantryEvent {
  final String ideaId;
  final bool favourite;
  const PantryDishStarred(this.ideaId, {required this.favourite});
}

enum PantryFilter {
  all(null),
  favourites(null),
  breakfast(DishMeal.breakfast),
  lunch(DishMeal.lunch),
  dinner(DishMeal.dinner),
  snack(DishMeal.snack);

  final DishMeal? meal;
  const PantryFilter(this.meal);
}

class PantryState extends Equatable {
  final DishBook? book;
  final List<PantryItem> items;
  final PantryFilter filter;
  final List<DishIdea> ideas;
  final Set<String> favourites;

  /// Ingredient ids of [items].
  final Set<String> atHome;

  const PantryState({
    this.book,
    this.items = const [],
    this.filter = PantryFilter.all,
    this.ideas = const [],
    this.favourites = const {},
    this.atHome = const {},
  });

  @override
  List<Object?> get props => [book, items, filter, ideas, favourites, atHome];
}

class PantryBloc extends Bloc<PantryEvent, PantryState> {
  final PantryRepository _repository;
  final DishBookDataSource _books;
  final Listenable? _reloadOn;

  /// [reloadOn] fires when another profile's boxes are opened.
  PantryBloc(this._repository, this._books, {Listenable? reloadOn})
    : _reloadOn = reloadOn,
      super(const PantryState()) {
    on<PantryEvent>(_onEvent, transformer: sequential());
    _reloadOn?.addListener(_reload);
  }

  void _reload() => add(const PantryLoadRequested());

  @override
  Future<void> close() {
    _reloadOn?.removeListener(_reload);
    return super.close();
  }

  Future<void> _onEvent(PantryEvent event, Emitter<PantryState> emit) async {
    var filter = state.filter;
    switch (event) {
      case PantryLoadRequested():
        break;
      case PantryTextAdded(:final text):
        await _repository.addItems([
          for (final (:name, :amount) in parsePantryText(text))
            PantryItem(name: name, amount: amount),
        ]);
      case PantryItemAdded(:final item):
        await _repository.addItems([item]);
      case PantryItemRemoved(:final item):
        await _repository.removeItem(item);
      case PantryAmountChanged(:final item, :final amount):
        await _repository.setAmount(item, amount);
      case PantryFilterChanged(filter: final chosen):
        filter = chosen;
      case PantryDishStarred(:final ideaId, :final favourite):
        await _repository.setFavouriteDish(ideaId, favourite: favourite);
    }
    final book = await _books.load();
    final items = _repository.getItems();
    final favourites = _repository.getFavouriteDishes();
    final atHome = {
      for (final item in items) ?book.ingredientFor(item.name)?.id,
    };
    emit(
      PantryState(
        book: book,
        items: items,
        filter: filter,
        favourites: favourites,
        atHome: atHome,
        ideas: filter == PantryFilter.favourites
            ? ([for (final id in favourites) ?book.idea(id, atHome)]..sort((
                a,
                b,
              ) {
                final byMissing = a.missing.length.compareTo(b.missing.length);
                return byMissing != 0 ? byMissing : a.name.compareTo(b.name);
              }))
            : book.ideas(atHome, meal: filter.meal),
      ),
    );
  }
}
