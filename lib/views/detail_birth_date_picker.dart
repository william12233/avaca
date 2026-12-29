part of 'detail_view.dart';

class _BirthDatePickerResult {
  const _BirthDatePickerResult({this.date, this.clear = false});

  final DateTime? date;
  final bool clear;
}

class _BirthDatePickerSheet extends StatefulWidget {
  const _BirthDatePickerSheet({required this.initialDate});

  final DateTime? initialDate;

  @override
  State<_BirthDatePickerSheet> createState() => _BirthDatePickerSheetState();
}

class _BirthDatePickerSheetState extends State<_BirthDatePickerSheet> {
  static const double _itemExtent = 48;
  static const int _firstYear = 1900;

  late final DateTime _today;
  late int _year;
  late int _month;
  late int _day;
  late final FixedExtentScrollController _yearController;
  late final FixedExtentScrollController _monthController;
  late final FixedExtentScrollController _dayController;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _today = DateTime(now.year, now.month, now.day);
    final initial = widget.initialDate == null
        ? DateTime(_today.year - 20, _today.month, _today.day)
        : _clampToToday(widget.initialDate!);
    _year = initial.year.clamp(_firstYear, _today.year).toInt();
    _month = initial.month;
    _day = initial.day;
    _clampParts();
    _yearController = FixedExtentScrollController(
      initialItem: _today.year - _year,
    );
    _monthController = FixedExtentScrollController(initialItem: _month - 1);
    _dayController = FixedExtentScrollController(initialItem: _day - 1);
  }

  @override
  void dispose() {
    _yearController.dispose();
    _monthController.dispose();
    _dayController.dispose();
    super.dispose();
  }

  DateTime _clampToToday(DateTime value) {
    final normalized = DateTime(value.year, value.month, value.day);
    return normalized.isAfter(_today) ? _today : normalized;
  }

  int get _maxMonth => _year == _today.year ? _today.month : 12;

  int get _maxDay {
    final monthDays = DateTime(_year, _month + 1, 0).day;
    if (_year == _today.year && _month == _today.month) {
      return monthDays < _today.day ? monthDays : _today.day;
    }
    return monthDays;
  }

  void _clampParts() {
    if (_month > _maxMonth) _month = _maxMonth;
    if (_day > _maxDay) _day = _maxDay;
  }

  void _syncControllers() {
    if (_monthController.hasClients &&
        _monthController.selectedItem != _month - 1) {
      _monthController.jumpToItem(_month - 1);
    }
    if (_dayController.hasClients && _dayController.selectedItem != _day - 1) {
      _dayController.jumpToItem(_day - 1);
    }
  }

  void _changeYear(int index) {
    setState(() {
      _year = _today.year - index;
      _clampParts();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncControllers());
  }

  void _changeMonth(int index) {
    setState(() {
      _month = index + 1;
      _clampParts();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncControllers());
  }

  void _changeDay(int index) {
    setState(() {
      _day = index + 1;
    });
  }

  /// Mouse-wheel support (Windows): one wheel notch moves one item.
  void _onWheel(
    PointerSignalEvent event,
    FixedExtentScrollController controller,
    int itemCount,
  ) {
    if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) return;
    final step = event.scrollDelta.dy > 0 ? 1 : -1;
    final target = (controller.selectedItem + step).clamp(0, itemCount - 1);
    if (target == controller.selectedItem) return;
    controller.jumpToItem(target);
  }

  Widget _wheelColumn({
    required String header,
    required FixedExtentScrollController controller,
    required int itemCount,
    required ValueChanged<int> onChanged,
    required Key pickerKey,
    required String Function(int index) label,
    required BoxDecoration overlayDecoration,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        children: [
          Text(
            header,
            style: TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: CupertinoPicker(
                    key: pickerKey,
                    scrollController: controller,
                    itemExtent: _itemExtent,
                    useMagnifier: true,
                    magnification: 1.08,
                    selectionOverlay: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: overlayDecoration,
                    ),
                    onSelectedItemChanged: onChanged,
                    children: List.generate(
                      itemCount,
                      (index) => Center(child: Text(label(index))),
                    ),
                  ),
                ),
                // Translucent overlay on top: hit-tested first, so its
                // pointer-signal registration wins over the picker's
                // own wheel handling (which flings several items per
                // notch). Drag and tap pass through untouched.
                Positioned.fill(
                  child: Listener(
                    behavior: HitTestBehavior.translucent,
                    onPointerSignal: (event) {
                      if (event is PointerScrollEvent) {
                        GestureBinding.instance.pointerSignalResolver.register(
                          event,
                          (resolved) =>
                              _onWheel(resolved, controller, itemCount),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final overlay = Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: colorScheme.primary.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(_detailPickerOverlayRadius),
      ),
    );

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(AppShapeTokens.pillRadius),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              l10n.birthDate,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 216,
              child: Row(
                children: [
                  _wheelColumn(
                    header: l10n.pickerYear,
                    controller: _yearController,
                    itemCount: _today.year - _firstYear + 1,
                    onChanged: _changeYear,
                    pickerKey: const Key('birth-date-year-picker'),
                    label: (index) => '${_today.year - index}',
                    overlayDecoration: overlay.decoration! as BoxDecoration,
                  ),
                  _wheelColumn(
                    header: l10n.pickerMonth,
                    controller: _monthController,
                    itemCount: _maxMonth,
                    onChanged: _changeMonth,
                    pickerKey: const Key('birth-date-month-picker'),
                    label: (index) => '${index + 1}',
                    overlayDecoration: overlay.decoration! as BoxDecoration,
                  ),
                  _wheelColumn(
                    header: l10n.pickerDay,
                    controller: _dayController,
                    itemCount: _maxDay,
                    onChanged: _changeDay,
                    pickerKey: const Key('birth-date-day-picker'),
                    label: (index) => '${index + 1}',
                    overlayDecoration: overlay.decoration! as BoxDecoration,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.cancel),
                ),
                TextButton(
                  onPressed: () => Navigator.of(
                    context,
                  ).pop(const _BirthDatePickerResult(clear: true)),
                  child: Text(l10n.clear),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(
                    _BirthDatePickerResult(date: DateTime(_year, _month, _day)),
                  ),
                  child: Text(l10n.done),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
