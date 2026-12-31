import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:logging/logging.dart';
import 'package:opennutritracker/core/presentation/widgets/activity_card.dart';
import 'package:opennutritracker/core/presentation/widgets/app_card.dart';
import 'package:opennutritracker/core/styles/app_palette.dart';
import 'package:opennutritracker/core/styles/dimens.dart';
import 'package:opennutritracker/core/utils/locator.dart';
import 'package:opennutritracker/features/steps/data/steps_repository.dart';
import 'package:opennutritracker/generated/l10n.dart';

/// The steps of [day], in a row like the activities it sits among. Tapping it
/// writes them down.
class StepsCard extends StatefulWidget {
  final DateTime day;
  final EdgeInsetsGeometry padding;

  const StepsCard({
    super.key,
    required this.day,
    this.padding = const EdgeInsets.symmetric(
      horizontal: Dimens.spacing16,
      vertical: Dimens.spacing4,
    ),
  });

  @override
  State<StepsCard> createState() => _StepsCardState();
}

class _StepsCardState extends State<StepsCard> {
  static final _log = Logger('StepsCard');

  final _repository = locator<StepsRepository>();
  int? _steps;

  @override
  void initState() {
    super.initState();
    _repository.addListener(_load);
    _load();
  }

  @override
  void didUpdateWidget(StepsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Home rebuilds on every refresh, which is when the day may have turned
    // or the data been cleared.
    _load();
  }

  @override
  void dispose() {
    _repository.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final day = widget.day;
    try {
      final steps = await _repository.stepsOn(day);
      if (!mounted || day != widget.day || steps == _steps) return;
      setState(() => _steps = steps);
    } on StateError catch (error) {
      // A profile switch is under way; the repository notifies when it ends.
      _log.fine('Steps not read', error);
    }
  }

  Future<void> _edit() async {
    final day = widget.day;
    final steps = await showDialog<int>(
      context: context,
      builder: (_) => _StepsDialog(steps: _steps),
    );
    if (steps != null) await _repository.setSteps(day, steps);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final palette = Theme.of(context).brightness == Brightness.dark
        ? AppPalette.dark
        : AppPalette.light;
    final accent = Theme.of(context).colorScheme.primary;
    final textTheme = Theme.of(context).textTheme;
    final steps = _steps;
    return Padding(
      padding: widget.padding,
      child: Semantics(
        identifier: 'steps-card',
        button: true,
        child: AppCard(
          borderRadius: Dimens.radiusM,
          onTap: _edit,
          padding: const EdgeInsets.all(Dimens.spacing12),
          child: Row(
            children: [
              Container(
                width: IntakeThumb.size,
                height: IntakeThumb.size,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(Dimens.radiusS),
                ),
                child: Icon(
                  Icons.directions_walk_rounded,
                  color: accent,
                  size: 24,
                ),
              ),
              const SizedBox(width: Dimens.spacing12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.stepsTitle,
                      style: textTheme.titleSmall?.copyWith(
                        color: palette.textStrong,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      steps == null
                          ? s.stepsEmptyHint
                          : s.stepsCountLabel(
                              steps,
                              _formatSteps(context, steps),
                            ),
                      style: steps == null
                          ? textTheme.bodySmall?.copyWith(
                              color: palette.textMuted,
                            )
                          : textTheme.titleMedium?.copyWith(
                              color: palette.textStrong,
                              fontWeight: FontWeight.w700,
                            ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Dimens.spacing8),
              Icon(
                steps == null ? Icons.add_rounded : Icons.edit_outlined,
                color: accent,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mexico writes 6,500 where plain Spanish formatting gives 6.500.
String _formatSteps(BuildContext context, int steps) {
  final language = Localizations.localeOf(context).languageCode;
  return NumberFormat.decimalPattern(
    language == 'es' ? 'es_MX' : language,
  ).format(steps);
}

/// Pops the new total, 0 to remove it, or null when nothing is to change.
class _StepsDialog extends StatefulWidget {
  final int? steps;

  const _StepsDialog({this.steps});

  @override
  State<_StepsDialog> createState() => _StepsDialogState();
}

class _StepsDialogState extends State<_StepsDialog> {
  late final _input = TextEditingController(text: widget.steps?.toString());
  String? _error;

  @override
  void initState() {
    super.initState();
    // The total is written anew far more often than one digit is corrected.
    _input.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _input.text.length,
    );
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _save() {
    final steps = int.tryParse(_input.text);
    if (steps == null || steps > StepsRepository.maxSteps) {
      setState(
        () => _error = S
            .of(context)
            .stepsInvalidLabel(_formatSteps(context, StepsRepository.maxSteps)),
      );
      return;
    }
    Navigator.of(context).pop(steps);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(s.stepsTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            identifier: 'steps-input',
            child: TextField(
              controller: _input,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: InputDecoration(
                labelText: s.stepsInputLabel,
                helperText: s.stepsGoalNote,
                helperMaxLines: 4,
                errorText: _error,
                errorMaxLines: 3,
              ),
              onSubmitted: (_) => _save(),
            ),
          ),
          if (widget.steps != null)
            Semantics(
              identifier: 'steps-remove',
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(0),
                child: Text(s.pantryRemoveLabel),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.dialogCancelLabel),
        ),
        Semantics(
          identifier: 'steps-save',
          child: FilledButton(onPressed: _save, child: Text(s.pantrySaveLabel)),
        ),
      ],
    );
  }
}
