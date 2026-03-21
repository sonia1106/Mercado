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
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
          useMaterial3: true,
        ),
        home: GroceryListScreen(cameras: cameras),
      ),
    );
  }
}

class GroceryListScreen extends StatelessWidget {
  final List<CameraDescription> cameras;

  const GroceryListScreen({super.key, required this.cameras});

  @override
  Widget build(BuildContext context) {
    final groceryProvider = Provider.of<GroceryProvider>(context);
    final items = groceryProvider.items;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lista de Mercado'),
        centerTitle: true,
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Center(
              child: Text(
                'Total: \$${groceryProvider.totalBudget.toStringAsFixed(2)}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ),
        ],
      ),
      body: items.isEmpty
          ? const Center(
              child: Text('La lista está vacía. ¡Agrega algunos productos!'),
            )
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    children: [
                      if (items.any((item) => !item.isBought))
                        const ListTile(
                          title: Text('PENDIENTES',
                              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                        ),
                      ...items.where((item) => !item.isBought).map((item) => _buildListItem(context, item, groceryProvider)),
                      if (items.any((item) => item.isBought))
                        const ListTile(
                          title: Text('COMPRADOS',
                              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                        ),
                      ...items.where((item) => item.isBought).map((item) => _buildListItem(context, item, groceryProvider)),
                      const SizedBox(height: 80), // Space for FABs
                    ],
                  ),
                ),
              ],
            ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          FloatingActionButton.extended(
            heroTag: 'add_manual',
            onPressed: () => _showAddItemDialog(context),
            label: const Text('Agregar'),
            icon: const Icon(Icons.add),
          ),
          FloatingActionButton.extended(
            heroTag: 'camera',
            onPressed: () {
               if (cameras.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('No hay cámaras disponibles')),
                );
                return;
              }
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (ctx) => CameraScreen(cameras: cameras),
                ),
              );
            },
            label: const Text('Escanear'),
            icon: const Icon(Icons.camera_alt),
            backgroundColor: Colors.teal.shade700,
            foregroundColor: Colors.white,
          ),
        ],
      ),
    );
  }

  void _showAddItemDialog(BuildContext context) {
    final nameController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nuevo Producto'),
        content: TextField(
          controller: nameController,
          autofocus: true,
          decoration: const InputDecoration(labelText: '¿Qué falta comprar?'),
          onSubmitted: (_) {
            final name = nameController.text;
            if (name.isNotEmpty) {
              Provider.of<GroceryProvider>(context, listen: false).addItem(name);
              Navigator.of(ctx).pop();
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final name = nameController.text;
              if (name.isNotEmpty) {
                Provider.of<GroceryProvider>(context, listen: false).addItem(name);
                Navigator.of(ctx).pop();
              }
            },
            child: const Text('Agregar a la lista'),
          ),
        ],
      ),
    );
  }

  Widget _buildListItem(BuildContext context, GroceryItem item, GroceryProvider provider) {
    return Dismissible(
      key: ValueKey(item.id),
      background: Container(
        color: Theme.of(context).colorScheme.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
        child: const Icon(Icons.delete, color: Colors.white, size: 40),
      ),
      direction: DismissDirection.endToStart,
      onDismissed: (direction) {
        provider.removeItem(item.id);
      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 4),
        elevation: item.isBought ? 0 : 2,
        color: item.isBought ? Colors.green.shade50 : null,
        child: ListTile(
          leading: item.isBought
              ? const Icon(Icons.check_circle, color: Colors.green)
              : const Icon(Icons.radio_button_unchecked),
          title: Text(
            item.name,
            style: TextStyle(
              decoration: item.isBought ? TextDecoration.lineThrough : null,
              fontWeight: item.isBought ? FontWeight.normal : FontWeight.bold,
            ),
          ),
          subtitle: item.isBought
              ? Text('Cantidad: ${item.quantity} | Unitario: \$${item.cost.toStringAsFixed(2)}')
              : null,
          trailing: item.isBought
              ? Text(
                  '\$${item.totalCost.toStringAsFixed(2)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                )
              : null,
          onTap: () {
            if (!item.isBought) {
              _showMarkAsBoughtDialog(context, item);
            } else {
              // Option to unmark if needed, or just do nothing
              provider.toggleBought(item.id);
            }
          },
          onLongPress: () => _showEditItemDialog(context, item),
        ),
      ),
    );
  }

  void _showMarkAsBoughtDialog(BuildContext context, GroceryItem item) {
    final quantityController = TextEditingController(text: "1");
    final costController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Comprando: ${item.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: quantityController,
              decoration: const InputDecoration(labelText: 'Cantidad'),
              keyboardType: TextInputType.number,
              autofocus: true,
            ),
            TextField(
              controller: costController,
              decoration: const InputDecoration(labelText: 'Costo Unitario'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Aún no'),
          ),
          ElevatedButton(
            onPressed: () {
              final quantity = int.tryParse(quantityController.text) ?? 1;
              final cost = double.tryParse(costController.text) ?? 0.0;
              Provider.of<GroceryProvider>(context, listen: false)
                  .toggleBought(item.id, quantity: quantity, cost: cost);
              Navigator.of(ctx).pop();
            },
            child: const Text('Comprado'),
          ),
        ],
      ),
    );
  }

  void _showEditItemDialog(BuildContext context, GroceryItem item) {
    final nameController = TextEditingController(text: item.name);
    final quantityController = TextEditingController(text: item.quantity.toString());
    final costController = TextEditingController(text: item.cost.toString());

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Editar Producto'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            TextField(
              controller: quantityController,
              decoration: const InputDecoration(labelText: 'Cantidad'),
              keyboardType: TextInputType.number,
            ),
            TextField(
              controller: costController,
              decoration: const InputDecoration(labelText: 'Costo Unitario'),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final name = nameController.text;
              final quantity = int.tryParse(quantityController.text) ?? 1;
              final cost = double.tryParse(costController.text) ?? 0.0;
              if (name.isNotEmpty) {
                Provider.of<GroceryProvider>(context, listen: false)
                    .updateItem(item.id, name, quantity, cost);
                Navigator.of(ctx).pop();
              }
            },
            child: const Text('Actualizar'),
          ),
        ],
      ),
    );
  }
}

