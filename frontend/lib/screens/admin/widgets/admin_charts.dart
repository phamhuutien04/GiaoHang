part of '../admin_workspace.dart';

class _TimeChart extends StatefulWidget {
  const _TimeChart(
      {super.key, required this.rows, required this.days, required this.money});
  final List<Map<String, dynamic>> rows;
  final int days;
  final bool money;

  @override
  State<_TimeChart> createState() => _TimeChartState();
}

class _TimeChartState extends State<_TimeChart> {
  int? _selected;

  double _value(Map<String, dynamic> row) =>
      double.tryParse('${row['total']}') ?? 0;

  String _number(double value) =>
      _format(value.round(), widget.money ? 'amount' : '');

  String _date(Object? value) {
    final date = DateTime.tryParse('$value');
    return date == null ? '—' : '${date.day}/${date.month}';
  }

  String _range(Map<String, dynamic> row) {
    final first = _date(row['day']);
    final last = _date(row['through']);
    return row['through'] == null || first == last ? first : '$first – $last';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rows = widget.rows;
    if (rows.isEmpty) {
      return const SizedBox(
          height: 160, child: Center(child: Text('Chưa có dữ liệu trong kỳ.')));
    }
    final selected = _selected?.clamp(0, rows.length - 1);
    final selection = selected == null ? null : rows[selected];
    final summary = rows.fold<double>(0, (sum, row) => sum + _value(row));
    final max = rows.fold<double>(
        0, (peak, row) => _value(row) > peak ? _value(row) : peak);
    final step = (max / 4).ceil().clamp(1, double.infinity);
    final ceiling = step * 4;
    final grouped = widget.days == 90
        ? 'nhóm 7 ngày'
        : widget.days == 30
            ? 'nhóm 2 ngày'
            : 'ngày';
    final unit = widget.money ? 'Số tiền (₫)' : 'Số lượng';
    final compactMoney = widget.money && ceiling >= 1000000;
    const height = 186.0;
    final labelStyle = TextStyle(
        color: scheme.onSurfaceVariant,
        fontSize: 12,
        fontWeight: FontWeight.w500);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 6,
          children: [
            Text('$unit theo $grouped', style: labelStyle),
            Text(
                selection == null
                    ? 'Tổng trong kỳ: ${_number(summary)}'
                    : '${_range(selection)}: ${_number(_value(selection))}',
                style: TextStyle(
                    color: scheme.onSurface, fontWeight: FontWeight.w700)),
          ]),
      const SizedBox(height: 14),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          height: height + 14,
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var tick = 4; tick >= 0; tick--)
                  Text(
                    compactMoney
                        ? '${(step * tick / 1000000).toStringAsFixed(1)} tr'
                        : _number((step * tick).toDouble()),
                    style: labelStyle,
                  ),
              ]),
        ),
        const SizedBox(width: 9),
        Expanded(child: LayoutBuilder(builder: (context, size) {
          final labelSlots = (size.maxWidth / 55).floor().clamp(2, 8);
          final interval = ((rows.length - 1) / (labelSlots - 1))
              .ceil()
              .clamp(1, rows.length);
          return Stack(children: [
            Positioned(
                left: 0,
                right: 0,
                top: 7,
                height: height + 1,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(5,
                      (_) => Divider(height: 1, color: scheme.outlineVariant)),
                )),
            Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Row(children: [
                  for (var index = 0; index < rows.length; index++)
                    Expanded(
                        child: Column(children: [
                      Tooltip(
                        message:
                            '${_range(rows[index])}: ${_number(_value(rows[index]))}',
                        child: Semantics(
                          label:
                              '${_range(rows[index])}: ${_number(_value(rows[index]))}',
                          button: true,
                          selected: selected == index,
                          child: InkWell(
                            onTap: () => setState(() =>
                                _selected = selected == index ? null : index),
                            child: SizedBox(
                                height: height,
                                width: double.infinity,
                                child: Center(
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: FractionallySizedBox(
                                      widthFactor: .72,
                                      child: ConstrainedBox(
                                        constraints:
                                            const BoxConstraints(maxWidth: 46),
                                        child: Container(
                                          height: (_value(rows[index]) /
                                                  ceiling *
                                                  height)
                                              .clamp(2, height),
                                          decoration: BoxDecoration(
                                            color: _value(rows[index]) == 0
                                                ? scheme.outlineVariant
                                                : scheme.primary.withValues(
                                                    alpha: selected == null ||
                                                            selected == index
                                                        ? 1
                                                        : .48),
                                            borderRadius:
                                                const BorderRadius.vertical(
                                                    top: Radius.circular(4)),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                )),
                          ),
                        ),
                      ),
                      const SizedBox(height: 9),
                      SizedBox(
                          height: 17,
                          child: OverflowBox(
                            minWidth: 0,
                            maxWidth: 52,
                            child: index % interval == 0
                                ? Text(_date(rows[index]['day']),
                                    style: labelStyle, maxLines: 1)
                                : null,
                          )),
                    ])),
                ])),
          ]);
        })),
      ]),
      const SizedBox(height: 12),
      ExpansionTile(
        dense: true,
        tilePadding: EdgeInsets.zero,
        title: const Text('Xem số liệu chi tiết'),
        children: [
          for (final row in rows)
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  Expanded(child: Text(_range(row), style: labelStyle)),
                  Text(_number(_value(row)),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ])),
        ],
      ),
    ]);
  }
}

class _Chart extends StatelessWidget {
  const _Chart(this.title, this.rows);
  final String title;
  final List<Map<String, dynamic>> rows;

  double _value(Map<String, dynamic> row) =>
      double.tryParse('${row['total']}') ?? 0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sorted = [...rows]..sort((a, b) => _value(b).compareTo(_value(a)));
    final total = sorted.fold<double>(0, (sum, row) => sum + _value(row));
    return _AdminPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        if (total == 0)
          const Text('Chưa có dữ liệu trong kỳ.')
        else
          for (final row in sorted)
            Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(children: [
                  Row(children: [
                    Expanded(
                        child: Text(_format(row['label']),
                            style: TextStyle(color: scheme.onSurface))),
                    Text(
                        '${_value(row).round()}  ·  ${(_value(row) * 100 / total).round()}%',
                        style: TextStyle(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8),
                    color: scheme.primary,
                    backgroundColor: scheme.secondaryContainer,
                    value: _value(row) / total,
                  ),
                ])),
      ]),
    );
  }
}
