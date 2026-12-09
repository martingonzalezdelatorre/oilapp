import 'package:flutter/material.dart';

import '../models/fuel.dart';

/// Menú inferior para elegir el combustible. Los principales van en la barra;
/// el resto, en un modal que se abre con «Más».
class FuelBar extends StatelessWidget {
  const FuelBar({super.key, required this.selected, required this.onSelected});

  final FuelType? selected;
  final ValueChanged<FuelType?> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final extra = selected != null && !FuelType.primary.contains(selected);
    return Material(
      color: scheme.surface,
      elevation: 12,
      shadowColor: Colors.black54,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
          child: Row(
            children: [
              Expanded(
                child: _Item(
                  label: 'Todos',
                  icon: const Icon(Icons.apps_rounded),
                  selected: selected == null,
                  onTap: () => onSelected(null),
                ),
              ),
              for (final fuel in FuelType.primary)
                Expanded(
                  child: _Item(
                    label: fuel.short,
                    icon: FuelEmoji(fuel),
                    selected: fuel == selected,
                    onTap: () => onSelected(fuel),
                  ),
                ),
              Expanded(
                child: _Item(
                  label: extra ? selected!.short : 'Más',
                  icon: extra
                      ? FuelEmoji(selected!)
                      : const Icon(Icons.more_horiz_rounded),
                  selected: extra,
                  onTap: () async {
                    final result = await showFuelPicker(
                      context,
                      selected: selected,
                    );
                    if (result != null) onSelected(result.fuel);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Icono de un combustible. Con [badge] va sobre una cápsula de su color.
class FuelEmoji extends StatelessWidget {
  const FuelEmoji(this.fuel, {super.key, this.size = 24, this.badge = false});

  final FuelType fuel;
  final double size;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    if (!badge) return Icon(fuel.icon, size: size);
    return Container(
      width: size + 16,
      height: size + 16,
      decoration: BoxDecoration(
        color: fuel.color.withValues(alpha: .15),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(fuel.icon, size: size, color: fuel.color),
    );
  }
}

/// Resultado del modal; distingue «Todos» (fuel == null) de cerrar sin elegir.
typedef FuelChoice = ({FuelType? fuel});

/// Modal con todos los combustibles para filtrar.
Future<FuelChoice?> showFuelPicker(
  BuildContext context, {
  required FuelType? selected,
}) {
  return showModalBottomSheet<FuelChoice>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Filtrar por combustible',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              tileColor: selected == null ? scheme.primaryContainer : null,
              leading: const Icon(Icons.apps_rounded, size: 28),
              title: const Text(
                'Todos',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text('Sin filtrar'),
              onTap: () => Navigator.of(context).pop((fuel: null)),
            ),
            const SizedBox(height: 4),
            for (final fuel in FuelType.values)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                tileColor: fuel == selected ? scheme.primaryContainer : null,
                leading: FuelEmoji(fuel, badge: true),
                title: Text(
                  fuel.label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(fuel.description),
                trailing: fuel == selected
                    ? Icon(Icons.check_rounded, color: scheme.primary)
                    : null,
                onTap: () => Navigator.of(context).pop((fuel: fuel)),
              ),
          ],
        ),
      );
    },
  );
}

class _Item extends StatelessWidget {
  const _Item({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Widget icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? scheme.onPrimary : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? scheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconTheme(
                data: IconThemeData(color: fg, size: 24),
                child: SizedBox(height: 28, child: Center(child: icon)),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
