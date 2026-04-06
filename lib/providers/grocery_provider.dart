import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../models/grocery_item.dart';

class GroceryProvider with ChangeNotifier {
  List<GroceryItem> _items = [];
  List<String> _customUnits = [];

  List<String> get availableUnits => [
        'Unidad',
        'Kilo',
        'Cuartilla',
        'Montón de (bs)',
        ..._customUnits,
        '➕ Nueva medida...',
        '⚙️ Administrar medidas...'
      ];

  List<GroceryItem> get items => [..._items];

  double get totalBudget {
    return _items.where((item) => item.isBought).fold(0.0, (sum, item) => sum + item.totalCost);
  }

  Future<void> loadItems() async {
    final prefs = await SharedPreferences.getInstance();
    final String? itemsData = prefs.getString('grocery_items');
    if (itemsData != null) {
      final List<dynamic> decodedData = json.decode(itemsData);
      _items = decodedData.map((item) => GroceryItem.fromMap(item)).toList();
    }
    final List<String>? customUnitsData = prefs.getStringList('custom_units');
    if (customUnitsData != null) {
      _customUnits = customUnitsData;
    }
    notifyListeners();
  }

  Future<void> saveItems() async {
    final prefs = await SharedPreferences.getInstance();
    final String encodedData = json.encode(_items.map((item) => item.toMap()).toList());
    await prefs.setString('grocery_items', encodedData);
  }

  Future<void> addCustomUnit(String unit) async {
    if (unit.isNotEmpty && !availableUnits.contains(unit)) {
      _customUnits.add(unit);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('custom_units', _customUnits);
      notifyListeners();
    }
  }

  Future<void> removeCustomUnit(String unit) async {
    if (_customUnits.contains(unit)) {
      _customUnits.remove(unit);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('custom_units', _customUnits);
      notifyListeners();
    }
  }

  Future<void> editCustomUnit(String oldUnit, String newUnit) async {
    final index = _customUnits.indexOf(oldUnit);
    if (index >= 0 && newUnit.isNotEmpty && !availableUnits.contains(newUnit)) {
      _customUnits[index] = newUnit;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('custom_units', _customUnits);
      for (int i = 0; i < _items.length; i++) {
        if (_items[i].unit == oldUnit) {
          _items[i] = _items[i].copyWith(unit: newUnit);
        }
      }
      saveItems();
      notifyListeners();
    }
  }

  void addItem(String name, {int quantity = 1, double cost = 0.0, String? imageUrl, bool isBought = false, String unit = 'Unidad'}) {
    final newItem = GroceryItem(
      id: DateTime.now().toString(),
      name: name,
      quantity: quantity,
      cost: cost,
      imageUrl: imageUrl,
      isBought: isBought,
      unit: unit,
    );
    _items.add(newItem);
    saveItems();
    notifyListeners();
  }

  void removeItem(String id) {
    _items.removeWhere((item) => item.id == id);
    saveItems();
    notifyListeners();
  }

  void toggleBought(String id, {int? quantity, double? cost, String? unit}) {
    final index = _items.indexWhere((item) => item.id == id);
    if (index >= 0) {
      final item = _items[index];
      _items[index] = item.copyWith(
        isBought: !item.isBought,
        quantity: quantity ?? item.quantity,
        cost: cost ?? item.cost,
        unit: unit ?? item.unit,
      );
      saveItems();
      notifyListeners();
    }
  }

  void updateItem(String id, String name, int quantity, double cost, {bool? isBought, String? unit}) {
    final index = _items.indexWhere((item) => item.id == id);
    if (index >= 0) {
      _items[index] = GroceryItem(
        id: id,
        name: name,
        quantity: quantity,
        cost: cost,
        imageUrl: _items[index].imageUrl,
        isBought: isBought ?? _items[index].isBought,
        unit: unit ?? _items[index].unit,
      );
      saveItems();
      notifyListeners();
    }
  }

  void clearItems() {
    _items.clear();
    saveItems();
    notifyListeners();
  }
}
