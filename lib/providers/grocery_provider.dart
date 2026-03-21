import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../models/grocery_item.dart';

class GroceryProvider with ChangeNotifier {
  List<GroceryItem> _items = [];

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
      notifyListeners();
    }
  }

  Future<void> saveItems() async {
    final prefs = await SharedPreferences.getInstance();
    final String encodedData = json.encode(_items.map((item) => item.toMap()).toList());
    await prefs.setString('grocery_items', encodedData);
  }

  void addItem(String name, {int quantity = 1, double cost = 0.0, String? imageUrl, bool isBought = false}) {
    final newItem = GroceryItem(
      id: DateTime.now().toString(),
      name: name,
      quantity: quantity,
      cost: cost,
      imageUrl: imageUrl,
      isBought: isBought,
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

  void toggleBought(String id, {int? quantity, double? cost}) {
    final index = _items.indexWhere((item) => item.id == id);
    if (index >= 0) {
      final item = _items[index];
      _items[index] = item.copyWith(
        isBought: !item.isBought,
        quantity: quantity ?? item.quantity,
        cost: cost ?? item.cost,
      );
      saveItems();
      notifyListeners();
    }
  }

  void updateItem(String id, String name, int quantity, double cost, {bool? isBought}) {
    final index = _items.indexWhere((item) => item.id == id);
    if (index >= 0) {
      _items[index] = GroceryItem(
        id: id,
        name: name,
        quantity: quantity,
        cost: cost,
        imageUrl: _items[index].imageUrl,
        isBought: isBought ?? _items[index].isBought,
      );
      saveItems();
      notifyListeners();
    }
  }
}
