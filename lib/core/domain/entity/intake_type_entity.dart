import 'package:flutter/material.dart';
import 'package:opennutritracker/core/data/dbo/intake_type_dbo.dart';
import 'package:opennutritracker/core/utils/custom_icons.dart';

enum IntakeTypeEntity {
  breakfast,
  middaySnack,
  lunch,

  /// The afternoon snack. It was the only snack before [middaySnack] existed,
  /// so the name stays: it is the key in backups and stored preferences.
  snack,
  dinner;

  factory IntakeTypeEntity.fromIntakeTypeDBO(IntakeTypeDBO intakeTypeDBO) {
    IntakeTypeEntity intakeTypeEntity;
    switch (intakeTypeDBO) {
      case IntakeTypeDBO.breakfast:
        intakeTypeEntity = IntakeTypeEntity.breakfast;
        break;
      case IntakeTypeDBO.lunch:
        intakeTypeEntity = IntakeTypeEntity.lunch;
        break;
      case IntakeTypeDBO.dinner:
        intakeTypeEntity = IntakeTypeEntity.dinner;
        break;
      case IntakeTypeDBO.snack:
        intakeTypeEntity = IntakeTypeEntity.snack;
        break;
      case IntakeTypeDBO.middaySnack:
        intakeTypeEntity = IntakeTypeEntity.middaySnack;
        break;
    }
    return intakeTypeEntity;
  }

  /// Snacks are extras: a day without them is not missing anything.
  bool get isOptional =>
      this == IntakeTypeEntity.middaySnack || this == IntakeTypeEntity.snack;

  IconData getIconData() {
    IconData icon;
    switch (this) {
      case IntakeTypeEntity.breakfast:
        icon = Icons.bakery_dining_outlined;
        break;
      case IntakeTypeEntity.lunch:
        icon = Icons.lunch_dining_outlined;
        break;
      case IntakeTypeEntity.dinner:
        icon = Icons.dinner_dining_outlined;
        break;
      case IntakeTypeEntity.snack:
        icon = Icons.cookie_outlined;
        break;
      case IntakeTypeEntity.middaySnack:
        icon = CustomIcons.food_apple_outline;
    }
    return icon;
  }
}
