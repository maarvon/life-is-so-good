import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/features/habits/domain/entity/habit_entity.dart';
import 'package:opennutritracker/generated/l10n.dart';

const _toothKey = 'tooth';

/// Icons a habit can have. Keys are stored: add, never rename.
const _icons = <String, IconData>{
  'shower': Icons.shower_outlined,
  'skincare': Icons.spa_outlined,
  'medication': Icons.medication_outlined,
  'water': Icons.water_drop_outlined,
  'sleep': Icons.bedtime_outlined,
  'walk': Icons.directions_walk_rounded,
  'exercise': Icons.fitness_center_rounded,
  'read': Icons.menu_book_rounded,
  'calm': Icons.self_improvement_rounded,
  'food': Icons.restaurant_rounded,
  'home': Icons.home_outlined,
  'heart': Icons.favorite_border_rounded,
  'star': Icons.star_border_rounded,
};

const defaultHabitIconKey = 'heart';

List<String> get habitIconKeys => [_toothKey, ..._icons.keys];

/// Material has no tooth, so that one is drawn from an asset.
class HabitIcon extends StatelessWidget {
  final String iconKey;
  final double size;
  final Color color;

  const HabitIcon({
    super.key,
    required this.iconKey,
    this.size = 24,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    if (iconKey == _toothKey) {
      return SvgPicture.asset(
        'assets/icon/habit_tooth.svg',
        width: size,
        height: size,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      );
    }
    return Icon(
      _icons[iconKey] ?? _icons[defaultHabitIconKey],
      size: size,
      color: color,
    );
  }
}

AppPalette habitPalette(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? AppPalette.dark
    : AppPalette.light;

extension HabitTitle on HabitEntity {
  String title(BuildContext context) {
    final s = S.of(context);
    return name ??
        switch (id) {
          'brush-teeth' => s.habitBrushTeethName,
          'shower' => s.habitShowerName,
          'skincare' => s.habitSkincareName,
          'medication' => s.habitMedicationName,
          _ => id,
        };
  }
}

extension HabitSlotStyle on HabitSlot {
  String label(BuildContext context) {
    final s = S.of(context);
    return switch (this) {
      HabitSlot.morning => s.habitSlotMorning,
      HabitSlot.afternoon => s.habitSlotAfternoon,
      HabitSlot.evening => s.habitSlotEvening,
      HabitSlot.anytime => s.habitSlotAnytime,
    };
  }

  IconData get icon => switch (this) {
    HabitSlot.morning => Icons.wb_sunny_outlined,
    HabitSlot.afternoon => Icons.wb_twilight_rounded,
    HabitSlot.evening => Icons.bedtime_outlined,
    HabitSlot.anytime => Icons.radio_button_unchecked_rounded,
  };
}
