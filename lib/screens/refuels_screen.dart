import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/refuel_stats.dart';
import '../data/refuels_service.dart';
import '../models/fuel.dart';
import '../models/refuel.dart';
import 'refuel_form_screen.dart';

const _monthNames = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun',
  'jul', 'ago', 'sep', 'oct', 'nov', 'dic', //
];

String _money(double v) => '${v.toStringAsFixed(2).replaceAll('.', ',')} €';
String _liters(double v) => '${v.toStringAsFixed(2).replaceAll('.', ',')} l';
String _dateText(DateTime d) =>
    '${d.day} ${_monthNames[d.month - 1]} ${d.year}';

/// Historial de repostajes y sus estadísticas.
class RefuelsScreen extends StatefulWidget {
  const RefuelsScreen({super.key, required this.service});

  final RefuelsService service;

  @override
  State<RefuelsScreen> createState() => _RefuelsScreenState();
}

class _RefuelsScreenState extends State<RefuelsScreen> {
  RefuelsService get _service => widget.service;

  @override
  void initState() {
    super.initState();
    _service.addListener(_onChange);
  }

  @override
  void dispose() {
    _service.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  Future<void> _export(BuildContext buttonContext) async {
    final items = _service.items;
    if (items.isEmpty) return;
    final box = buttonContext.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    try {
      final dir = await getTemporaryDirectory();
      final file = File(p.join(dir.path, 'repostajes.csv'));
      // BOM para que Excel reconozca el UTF-8.
      await file.writeAsString('﻿${refuelsToCsv(items)}');
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'text/csv')],
          subject: 'Mis repostajes',
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo exportar el archivo.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _edit(Refuel r) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => RefuelFormScreen(
        service: _service,
        stationId: r.stationId,
        stationName: r.stationName,
        initialFuel: r.fuel,
        existing: r,
      ),
    ),
  );

  Future<bool> _confirmDelete(Refuel r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Borrar repostaje?'),
        content: Text(
          '${r.stationName} · ${_dateText(r.date)} · ${_money(r.amount)}\n\n'
          'Se borrará también la foto. No se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (ok == true) await _service.delete(r);
    return false; // la lista se reconstruye sola al cambiar el servicio
  }

  void _showPhoto(Refuel r) {
    final path = _service.photoFile(r);
    if (path == null) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                child: Image.file(
                  File(path),
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: Colors.white70,
                      size: 48,
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  tooltip: 'Cerrar',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _service.items;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mis repostajes'),
          actions: [
            if (items.isNotEmpty)
              Builder(
                builder: (ctx) => IconButton(
                  onPressed: () => _export(ctx),
                  icon: const Icon(Icons.ios_share_rounded),
                  tooltip: 'Exportar a CSV',
                ),
              ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Historial'),
              Tab(text: 'Estadísticas'),
            ],
          ),
        ),
        body: items.isEmpty
            ? const _Empty()
            : TabBarView(
                children: [
                  _HistoryTab(
                    items: items,
                    service: _service,
                    onTap: _edit,
                    onPhoto: _showPhoto,
                    onDelete: _confirmDelete,
                  ),
                  _StatsTab(stats: RefuelStats.of(items)),
                ],
              ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.receipt_long_rounded, size: 56, color: scheme.primary),
            const SizedBox(height: 12),
            const Text(
              'Aún no has registrado repostajes',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Toca una gasolinera en el mapa y pulsa «Registrar repostaje» '
              'para anotar los litros, el importe y, si quieres, una foto del '
              'surtidor. Con ellos verás cuánto gastas y cuánto pagas por litro.',
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryTab extends StatelessWidget {
  const _HistoryTab({
    required this.items,
    required this.service,
    required this.onTap,
    required this.onPhoto,
    required this.onDelete,
  });

  final List<Refuel> items;
  final RefuelsService service;
  final ValueChanged<Refuel> onTap;
  final ValueChanged<Refuel> onPhoto;
  final Future<bool> Function(Refuel) onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final r = items[i];
        final photo = service.photoFile(r);
        return Dismissible(
          key: ValueKey(r.id),
          direction: DismissDirection.endToStart,
          confirmDismiss: (_) => onDelete(r),
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 24),
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.delete_outline_rounded),
          ),
          child: Material(
            color: scheme.surfaceContainerHighest.withValues(alpha: .5),
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onTap(r),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    if (photo != null) ...[
                      GestureDetector(
                        onTap: () => onPhoto(r),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.file(
                            File(photo),
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const SizedBox(
                              width: 56,
                              height: 56,
                              child: Icon(Icons.broken_image_outlined),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.stationName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_dateText(r.date)} · ${r.fuel.short}',
                            style: TextStyle(
                              fontSize: 13,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_liters(r.liters)} · '
                            '${formatPrice(r.pricePerLiter)} €/l',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      _money(r.amount),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StatsTab extends StatelessWidget {
  const _StatsTab({required this.stats});

  final RefuelStats stats;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final months = _lastMonths(stats.months, 12);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.9,
          children: [
            _StatCard('Gasto total', _money(stats.totalAmount)),
            _StatCard('Litros', _liters(stats.totalLiters)),
            _StatCard('Precio medio', '${formatPrice(stats.avgPrice)} €/l'),
            _StatCard(
              'Repostajes',
              '${stats.count} · ${_money(stats.avgAmount)} de media',
            ),
          ],
        ),
        const SizedBox(height: 20),
        _SectionTitle('Gasto por mes'),
        SizedBox(height: 200, child: _MonthlySpendChart(months: months)),
        if (months.where((m) => m.count > 0).length >= 2) ...[
          const SizedBox(height: 20),
          _SectionTitle('Precio medio pagado por litro'),
          SizedBox(height: 180, child: _PriceLineChart(months: months)),
        ],
        const SizedBox(height: 20),
        if (stats.consumption != null)
          _StatCard(
            'Consumo medio estimado',
            '${stats.consumption!.toStringAsFixed(1).replaceAll('.', ',')} l/100 km',
            note: 'Supone que llenas el depósito en cada repostaje.',
          )
        else
          Text(
            'Anota los kilómetros del coche en al menos dos repostajes para '
            'ver tu consumo en l/100 km.',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        if (stats.cheapest != null && stats.priciest != null) ...[
          const SizedBox(height: 20),
          _SectionTitle('Mejor y peor precio pagado'),
          _ExtremeTile(
            icon: Icons.trending_down_rounded,
            color: const Color(0xFF2E9E4F),
            refuel: stats.cheapest!,
          ),
          const SizedBox(height: 8),
          _ExtremeTile(
            icon: Icons.trending_up_rounded,
            color: const Color(0xFFC62828),
            refuel: stats.priciest!,
          ),
        ],
        const SizedBox(height: 20),
        _SectionTitle('Tus gasolineras'),
        for (final s in stats.stations.take(5))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              '${s.count} ${s.count == 1 ? 'repostaje' : 'repostajes'} · '
              '${formatPrice(s.avgPrice)} €/l de media',
            ),
            trailing: Text(
              _money(s.amount),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
      ],
    );
  }
}

/// Últimos [n] meses hasta el más reciente con datos; los meses sin
/// repostajes se rellenan a cero para que el eje no tenga saltos.
List<MonthStat> _lastMonths(List<MonthStat> months, int n) {
  if (months.isEmpty) return const [];
  final byMonth = {for (final m in months) m.month: m};
  final last = months.last.month;
  final out = <MonthStat>[];
  for (var i = n - 1; i >= 0; i--) {
    final m = DateTime(last.year, last.month - i);
    if (m.isBefore(months.first.month)) continue;
    out.add(byMonth[m] ?? MonthStat(m, 0, 0, 0));
  }
  return out;
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
    ),
  );
}

class _StatCard extends StatelessWidget {
  const _StatCard(this.label, this.value, {this.note});

  final String label;
  final String value;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, color: scheme.onPrimaryContainer),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: scheme.onPrimaryContainer,
              ),
            ),
          ),
          if (note != null)
            Text(
              note!,
              style: TextStyle(fontSize: 11, color: scheme.onPrimaryContainer),
            ),
        ],
      ),
    );
  }
}

class _ExtremeTile extends StatelessWidget {
  const _ExtremeTile({
    required this.icon,
    required this.color,
    required this.refuel,
  });

  final IconData icon;
  final Color color;
  final Refuel refuel;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: color),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          '${refuel.stationName} · ${_dateText(refuel.date)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      Text(
        '${formatPrice(refuel.pricePerLiter)} €/l',
        style: TextStyle(fontWeight: FontWeight.w800, color: color),
      ),
    ],
  );
}

Widget _monthLabel(List<MonthStat> months, double value, TitleMeta meta) {
  final i = value.toInt();
  if (value != i.toDouble() || i < 0 || i >= months.length) {
    return const SizedBox.shrink();
  }
  final m = months[i].month;
  // En series largas se salta un mes de cada dos para que no se pisen.
  if (months.length > 6 && i.isOdd) return const SizedBox.shrink();
  return SideTitleWidget(
    meta: meta,
    child: Text(_monthNames[m.month - 1], style: const TextStyle(fontSize: 11)),
  );
}

class _MonthlySpendChart extends StatelessWidget {
  const _MonthlySpendChart({required this.months});

  final List<MonthStat> months;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BarChart(
      BarChartData(
        gridData: const FlGridData(drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                child: Text(
                  '${v.toInt()} €',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, meta) => _monthLabel(months, v, meta),
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, _, rod, _) => BarTooltipItem(
              _money(rod.toY),
              const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < months.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: months[i].amount,
                  color: scheme.primary,
                  width: months.length > 8 ? 12 : 20,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(6),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _PriceLineChart extends StatelessWidget {
  const _PriceLineChart({required this.months});

  final List<MonthStat> months;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final spots = [
      for (var i = 0; i < months.length; i++)
        if (months[i].count > 0) FlSpot(i.toDouble(), months[i].avgPrice),
    ];
    final prices = spots.map((s) => s.y);
    final lo = prices.reduce((a, b) => a < b ? a : b);
    final hi = prices.reduce((a, b) => a > b ? a : b);
    return LineChart(
      LineChartData(
        minX: 0,
        maxX: (months.length - 1).toDouble(),
        minY: ((lo - 0.05) * 20).floor() / 20,
        maxY: ((hi + 0.05) * 20).ceil() / 20,
        gridData: const FlGridData(drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              getTitlesWidget: (v, meta) => SideTitleWidget(
                meta: meta,
                child: Text(
                  v.toStringAsFixed(2).replaceAll('.', ','),
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, meta) => _monthLabel(months, v, meta),
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (touched) => [
              for (final t in touched)
                LineTooltipItem(
                  '${formatPrice(t.y)} €/l',
                  const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: spots.length > 2,
            preventCurveOverShooting: true,
            color: scheme.primary,
            barWidth: 3,
            dotData: const FlDotData(),
          ),
        ],
      ),
    );
  }
}
