import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:camera/camera.dart';
import './providers/grocery_provider.dart';
import './models/grocery_item.dart';
import './screens/camera_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final cameras = await availableCameras();
  runApp(MyApp(cameras: cameras));
}

// ─── App Color Palette ────────────────────────────────────────────────────────
class AppColors {
  static const primary = Color(0xFF00BFA5);       // Teal A700
  static const primaryDark = Color(0xFF004D40);   // Teal 900
  static const accent = Color(0xFFFF9800);        // Orange 500
  static const surface = Color(0xFFF4F7F6);       // Light smooth background
  static const cardBg = Colors.white;
  static const bought = Color(0xFF00C853);        // Sharp green
  static const boughtBg = Color(0xFFF1F8E9);      // Light green bg
  static const pending = Color(0xFFFF9800);       // Vibrant orange
  static const destructive = Color(0xFFFF1744);   // Alert red
  static const textPrimary = Color(0xFF263238);   // Deep blue grey
  static const textSecondary = Color(0xFF607D8B); // Blue grey
}

class MyApp extends StatelessWidget {
  final List<CameraDescription> cameras;

  const MyApp({super.key, required this.cameras});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => GroceryProvider()..loadItems()),
      ],
      child: MaterialApp(
        title: 'Mercado App',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: AppColors.primary,
            primary: AppColors.primary,
            secondary: AppColors.accent,
            brightness: Brightness.light,
          ),
          useMaterial3: true,
          fontFamily: 'Roboto',
          scaffoldBackgroundColor: AppColors.surface,
          cardTheme: const CardThemeData(
            elevation: 8,
            shadowColor: Colors.black12,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(20)),
            ),
          ),
        ),
        home: GroceryListScreen(cameras: cameras),
      ),
    );
  }
}

void handleUnitChange(
    BuildContext context,
    String? val,
    StateSetter setState,
    void Function(String) onUnitSelected) {
  if (val == '⚙️ Administrar medidas...') {
    _showManageUnitsDialog(context);
  } else if (val == '➕ Nueva medida...') {
    final unitController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Nueva Medida', style: TextStyle(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: unitController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Ej. Litro, Paquete...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final newUnit = unitController.text.trim();
              if (newUnit.isNotEmpty) {
                Provider.of<GroceryProvider>(context, listen: false).addCustomUnit(newUnit);
                setState(() => onUnitSelected(newUnit));
              }
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
            ),
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
  } else if (val != null) {
    setState(() => onUnitSelected(val));
  }
}

void _showManageUnitsDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (ctx) => const _ManageUnitsDialog(),
  );
}

class _ManageUnitsDialog extends StatefulWidget {
  const _ManageUnitsDialog();

  @override
  State<_ManageUnitsDialog> createState() => _ManageUnitsDialogState();
}

class _ManageUnitsDialogState extends State<_ManageUnitsDialog> {
  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Administrar Medidas', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Consumer<GroceryProvider>(
              builder: (ctx, provider, child) {
                final custom = provider.availableUnits.where((u) => u != 'Unidad' && u != 'Kilo' && u != 'Cuartilla' && u != 'Montón de (bs)' && u != '➕ Nueva medida...' && u != '⚙️ Administrar medidas...').toList();
                
                if (custom.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No hay medidas personalizadas.', style: TextStyle(color: AppColors.textSecondary)),
                  );
                }

                return ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 300),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: custom.length,
                    itemBuilder: (ctx, i) {
                      final unit = custom[i];
                      return ListTile(
                        title: Text(unit),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, color: AppColors.primary),
                              onPressed: () => _editUnit(context, provider, unit),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: AppColors.destructive),
                              onPressed: () => provider.removeCustomUnit(unit),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      ),
    );
  }

  void _editUnit(BuildContext context, GroceryProvider provider, String oldUnit) {
    final controller = TextEditingController(text: oldUnit);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Editar Medida'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            onPressed: () {
              final newUnit = controller.text.trim();
              if (newUnit.isNotEmpty) {
                provider.editCustomUnit(oldUnit, newUnit);
              }
              Navigator.pop(ctx);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}

// ─── Main Screen ──────────────────────────────────────────────────────────────
class GroceryListScreen extends StatelessWidget {
  final List<CameraDescription> cameras;

  const GroceryListScreen({super.key, required this.cameras});

  @override
  Widget build(BuildContext context) {
    final groceryProvider = Provider.of<GroceryProvider>(context);
    final items = groceryProvider.items;
    final pendingItems = items.where((i) => !i.isBought).toList();
    final boughtItems = items.where((i) => i.isBought).toList();

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: CustomScrollView(
        slivers: [
          // ── Gradient SliverAppBar ────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 180,
            pinned: true,
            stretch: true,
            backgroundColor: AppColors.primaryDark,
            actions: [
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
                onSelected: (value) {
                  if (value == 'clear') {
                    _showClearListDialog(context);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'clear',
                    child: Row(
                      children: [
                        Icon(Icons.delete_sweep_rounded, color: AppColors.destructive, size: 20),
                        SizedBox(width: 8),
                        Text('Vaciar / Nueva Lista'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.primaryDark, AppColors.primary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.shopping_cart_rounded,
                                color: Colors.white70, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'MI MERCADO',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 13,
                                letterSpacing: 2.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Lista de Compras',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const Spacer(),
                        // Budget chip
                        _BudgetCard(total: groceryProvider.totalBudget),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // ── Stats Row ───────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: _StatsRow(
              total: items.length,
              pending: pendingItems.length,
              bought: boughtItems.length,
            ),
          ),

          // ── Empty State ─────────────────────────────────────────────────
          if (items.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: _EmptyState(),
            ),

          // ── Pending Section ─────────────────────────────────────────────
          if (pendingItems.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: _SectionHeader(
                label: 'PENDIENTES',
                count: pendingItems.length,
                color: AppColors.pending,
                icon: Icons.pending_actions_rounded,
              ),
            ),
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (ctx, i) => _GroceryListItem(
                  item: pendingItems[i],
                  provider: groceryProvider,
                ),
                childCount: pendingItems.length,
              ),
            ),
          ],

          // ── Bought Section ──────────────────────────────────────────────
          if (boughtItems.isNotEmpty) ...[
            SliverToBoxAdapter(
              child: _SectionHeader(
                label: 'COMPRADOS',
                count: boughtItems.length,
                color: AppColors.bought,
                icon: Icons.check_circle_outline_rounded,
              ),
            ),
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (ctx, i) => _GroceryListItem(
                  item: boughtItems[i],
                  provider: groceryProvider,
                ),
                childCount: boughtItems.length,
              ),
            ),
          ],

          // ── Bottom padding for FABs ──────────────────────────────────────
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),

      // ── FABs ────────────────────────────────────────────────────────────
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: _BottomFabs(
        cameras: cameras,
        onAdd: () => _showAddItemDialog(context),
      ),
    );
  }

  void _showAddItemDialog(BuildContext context) {
    final nameController = TextEditingController();
    String selectedUnit = 'Unidad';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => _StyledDialog(
          title: 'Nuevo Producto',
          icon: Icons.add_shopping_cart_rounded,
          iconColor: AppColors.primary,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              StyledTextField(
                controller: nameController,
                label: '¿Qué falta comprar?',
                autofocus: true,
                onSubmitted: (_) {
                  final name = nameController.text.trim();
                  if (name.isNotEmpty) {
                    Provider.of<GroceryProvider>(context, listen: false).addItem(name, unit: selectedUnit);
                    Navigator.of(ctx).pop();
                  }
                },
              ),
            ],
          ),
          actions: [
            _DialogCancelButton(onPressed: () => Navigator.of(ctx).pop()),
            _DialogConfirmButton(
              label: 'Agregar',
              onPressed: () {
                final name = nameController.text.trim();
                if (name.isNotEmpty) {
                  Provider.of<GroceryProvider>(context, listen: false).addItem(name, unit: selectedUnit);
                  Navigator.of(ctx).pop();
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showClearListDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => _StyledDialog(
        title: 'Vaciar Lista',
        subtitle: '¿Iniciar una nueva?',
        icon: Icons.warning_rounded,
        iconColor: AppColors.destructive,
        content: const Text(
          'Esto eliminará todos los pendientes y comprados. Esta acción no se puede deshacer.',
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          _DialogCancelButton(onPressed: () => Navigator.of(ctx).pop()),
          _DialogConfirmButton(
            label: 'Vaciar todo',
            color: AppColors.destructive,
            onPressed: () {
              Provider.of<GroceryProvider>(context, listen: false).clearItems();
              Navigator.of(ctx).pop();
            },
          ),
        ],
      ),
    );
  }
}

// ─── Budget Card ──────────────────────────────────────────────────────────────
class _BudgetCard extends StatelessWidget {
  final double total;
  const _BudgetCard({required this.total});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.account_balance_wallet_rounded,
              color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Text(
            'Total gastado: Bs.${total.toStringAsFixed(2)}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Stats Row ────────────────────────────────────────────────────────────────
class _StatsRow extends StatelessWidget {
  final int total, pending, bought;
  const _StatsRow({required this.total, required this.pending, required this.bought});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Row(
        children: [
          _StatChip(label: 'Total', value: '$total', color: AppColors.textSecondary),
          const SizedBox(width: 10),
          _StatChip(label: 'Pendientes', value: '$pending', color: AppColors.pending),
          const SizedBox(width: 10),
          _StatChip(label: 'Comprados', value: '$bought', color: AppColors.bought),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label, value;
  final Color color;
  const _StatChip({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(value,
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold, color: color)),
          Text(label,
              style: TextStyle(
                  fontSize: 11, color: color, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

// ─── Section Header ───────────────────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final IconData icon;
  const _SectionHeader(
      {required this.label, required this.count, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withAlpha(20),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 10),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 13,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                  color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Grocery List Item ────────────────────────────────────────────────────────
class _GroceryListItem extends StatelessWidget {
  final GroceryItem item;
  final GroceryProvider provider;
  const _GroceryListItem({required this.item, required this.provider});

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey(item.id),
      background: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.destructive,
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delete_rounded, color: Colors.white, size: 28),
            SizedBox(height: 4),
            Text('Eliminar',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => provider.removeItem(item.id),
      child: GestureDetector(
        onLongPress: () => _showEditItemDialog(context, item),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: item.isBought ? AppColors.boughtBg : AppColors.cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: item.isBought
                  ? AppColors.bought.withValues(alpha: 0.4)
                  : Colors.grey.withValues(alpha: 0.1),
            ),
            boxShadow: item.isBought
                ? []
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            leading: GestureDetector(
              onTap: () {
                if (!item.isBought) {
                  _showMarkAsBoughtDialog(context, item);
                } else {
                  provider.toggleBought(item.id);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: item.isBought
                      ? AppColors.bought
                      : AppColors.primary.withValues(alpha: 0.1),
                  border: Border.all(
                    color: item.isBought ? AppColors.bought : AppColors.primary,
                    width: 2,
                  ),
                ),
                child: Icon(
                  item.isBought ? Icons.check_rounded : Icons.add_rounded,
                  color: item.isBought ? Colors.white : AppColors.primary,
                  size: 20,
                ),
              ),
            ),
            title: Text(
              item.name,
              style: TextStyle(
                decoration:
                    item.isBought ? TextDecoration.lineThrough : null,
                decorationColor: AppColors.textSecondary,
                fontWeight:
                    item.isBought ? FontWeight.normal : FontWeight.w600,
                fontSize: 15,
                color: item.isBought
                    ? AppColors.textSecondary
                    : AppColors.textPrimary,
              ),
            ),
            subtitle: item.isBought
                ? Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _InfoBadge(
                            label: '×${item.quantity} ${item.unit}',
                            color: AppColors.bought),
                        _InfoBadge(
                            label: 'Bs.${item.cost.toStringAsFixed(2)} c/u',
                            color: AppColors.textSecondary),
                      ],
                    ),
                  )
                : null,
            trailing: item.isBought
                ? Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.bought,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Bs.${item.totalCost.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  )
                : Icon(Icons.chevron_right_rounded,
                    color: Colors.grey.withValues(alpha: 0.5)),
          ),
        ),
      ),
    );
  }

  void _showMarkAsBoughtDialog(BuildContext context, GroceryItem item) {
    final quantityController = TextEditingController(text: '1');
    final costController = TextEditingController();
    String selectedUnit = item.unit;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => _StyledDialog(
          title: 'Comprando',
          subtitle: item.name,
          icon: Icons.shopping_bag_rounded,
          iconColor: AppColors.bought,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              StyledTextField(
                controller: quantityController,
                label: 'Cantidad',
                keyboardType: TextInputType.number,
                autofocus: true,
              ),
              const SizedBox(height: 12),
              Consumer<GroceryProvider>(
                builder: (_, provider, _) {
                  return StyledDropdown(
                    value: provider.availableUnits.contains(selectedUnit) ? selectedUnit : provider.availableUnits.first,
                    items: provider.availableUnits,
                    label: 'Medida',
                    onChanged: (val) {
                      handleUnitChange(context, val, setState, (newVal) => selectedUnit = val == '➕ Nueva medida...' ? newVal : val!);
                    },
                  );
                },
              ),
              const SizedBox(height: 12),
              StyledTextField(
                controller: costController,
                label: 'Costo',
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                prefixText: 'Bs.',
              ),
            ],
          ),
          actions: [
            _DialogCancelButton(
                onPressed: () => Navigator.of(ctx).pop(),
                label: 'Aún no'),
            _DialogConfirmButton(
              label: 'Comprado ✓',
              color: AppColors.bought,
              onPressed: () {
                final quantity = int.tryParse(quantityController.text) ?? 1;
                final cost = double.tryParse(costController.text) ?? 0.0;
                Provider.of<GroceryProvider>(context, listen: false)
                    .toggleBought(item.id, quantity: quantity, cost: cost, unit: selectedUnit);
                Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showEditItemDialog(BuildContext context, GroceryItem item) {
    final nameController = TextEditingController(text: item.name);
    final quantityController =
        TextEditingController(text: item.quantity.toString());
    final costController = TextEditingController(text: item.cost.toString());
    String selectedUnit = item.unit;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => _StyledDialog(
          title: 'Editar Producto',
          icon: Icons.edit_rounded,
          iconColor: AppColors.primary,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              StyledTextField(
                  controller: nameController, label: 'Nombre', autofocus: true),
              const SizedBox(height: 12),
              StyledTextField(
                controller: quantityController,
                label: 'Cantidad',
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              Consumer<GroceryProvider>(
                builder: (_, provider, _) {
                  return StyledDropdown(
                    value: provider.availableUnits.contains(selectedUnit) ? selectedUnit : provider.availableUnits.first,
                    items: provider.availableUnits,
                    label: 'Medida',
                    onChanged: (val) {
                      handleUnitChange(context, val, setState, (newVal) => selectedUnit = val == '➕ Nueva medida...' ? newVal : val!);
                    },
                  );
                },
              ),
              const SizedBox(height: 12),
              StyledTextField(
                controller: costController,
                label: 'Costo unitario',
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                prefixText: 'Bs.',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Provider.of<GroceryProvider>(context, listen: false).removeItem(item.id);
                Navigator.of(ctx).pop();
              },
              style: TextButton.styleFrom(
                foregroundColor: AppColors.destructive,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              child: const Text('Eliminar', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            const Spacer(),
            _DialogCancelButton(onPressed: () => Navigator.of(ctx).pop()),
            _DialogConfirmButton(
              label: 'Actualizar',
              onPressed: () {
                final name = nameController.text.trim();
                final quantity = int.tryParse(quantityController.text) ?? 1;
                final cost = double.tryParse(costController.text) ?? 0.0;
                if (name.isNotEmpty) {
                  Provider.of<GroceryProvider>(context, listen: false)
                      .updateItem(item.id, name, quantity, cost, unit: selectedUnit);
                  Navigator.of(ctx).pop();
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Bottom FABs ──────────────────────────────────────────────────────────────
class _BottomFabs extends StatelessWidget {
  final List<CameraDescription> cameras;
  final VoidCallback onAdd;
  const _BottomFabs({required this.cameras, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          // Add manually
          FloatingActionButton.extended(
            heroTag: 'add_manual',
            onPressed: onAdd,
            label: const Text('Agregar',
                style: TextStyle(fontWeight: FontWeight.w700)),
            icon: const Icon(Icons.add_rounded),
            backgroundColor: AppColors.cardBg,
            foregroundColor: AppColors.primary,
            elevation: 4,
          ),
          // Scan with camera
          FloatingActionButton.extended(
            heroTag: 'camera',
            onPressed: () {
              if (cameras.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text('No hay cámaras disponibles'),
                    backgroundColor: AppColors.destructive,
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                );
                return;
              }
              Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (ctx) => CameraScreen(cameras: cameras)),
              );
            },
            label: const Text('Escanear',
                style: TextStyle(fontWeight: FontWeight.w700)),
            icon: const Icon(Icons.camera_alt_rounded),
            backgroundColor: AppColors.primaryDark,
            foregroundColor: Colors.white,
            elevation: 6,
          ),
        ],
      ),
    );
  }
}

// ─── Empty State ──────────────────────────────────────────────────────────────
class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withValues(alpha: 0.1),
            ),
            child: const Icon(Icons.shopping_cart_outlined,
                size: 50, color: AppColors.primary),
          ),
          const SizedBox(height: 20),
          const Text('Tu lista está vacía',
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          Text('Toca "Agregar" para empezar tu lista',
              style: TextStyle(
                  fontSize: 14, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

// ─── Info Badge ───────────────────────────────────────────────────────────────
class _InfoBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _InfoBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label,
          style: TextStyle(
              color: color, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }
}

// ─── Shared Dialog Widgets ────────────────────────────────────────────────────
class _StyledDialog extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color iconColor;
  final Widget content;
  final List<Widget> actions;

  const _StyledDialog({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.content,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: iconColor.withAlpha(20),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: iconColor, size: 22),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.bold)),
                    if (subtitle != null)
                      Text(subtitle!,
                          style: TextStyle(
                              fontSize: 13, color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),
            content,
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: actions
                  .map((a) => Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: a,
                      ))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class StyledTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final TextInputType? keyboardType;
  final bool autofocus;
  final String? prefixText;
  final ValueChanged<String>? onSubmitted;

  const StyledTextField({
    super.key,
    required this.controller,
    required this.label,
    this.keyboardType,
    this.autofocus = false,
    this.prefixText,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      autofocus: autofocus,
      onSubmitted: onSubmitted,
      decoration: InputDecoration(
        labelText: label,
        prefixText: prefixText,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide:
              const BorderSide(color: AppColors.primary, width: 2),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }
}

class StyledDropdown extends StatelessWidget {
  final String value;
  final List<String> items;
  final String label;
  final ValueChanged<String?> onChanged;

  const StyledDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.label,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      isExpanded: true,
      initialValue: value,
      items: items.map((i) => DropdownMenuItem(
        value: i, 
        child: Text(
          i, 
          overflow: TextOverflow.ellipsis,
        ),
      )).toList(),
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.primary),
    );
  }
}

class _DialogCancelButton extends StatelessWidget {
  final VoidCallback onPressed;
  final String label;
  const _DialogCancelButton(
      {required this.onPressed, this.label = 'Cancelar'});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.textSecondary,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      ),
      child: Text(label),
    );
  }
}

class _DialogConfirmButton extends StatelessWidget {
  final VoidCallback onPressed;
  final String label;
  final Color color;
  const _DialogConfirmButton({
    required this.onPressed,
    required this.label,
    this.color = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
      ),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
    );
  }
}
