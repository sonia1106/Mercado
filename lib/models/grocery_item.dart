
class GroceryItem {
  final String id;
  final String name;
  final int quantity;
  final double cost;
  final String? imageUrl;
  final bool isBought;
  final String unit;

  GroceryItem({
    required this.id,
    required this.name,
    this.quantity = 1,
    this.cost = 0.0,
    this.imageUrl,
    this.isBought = false,
    this.unit = 'Unidad',
  });

  double get totalCost => quantity * cost;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'quantity': quantity,
      'cost': cost,
      'imageUrl': imageUrl,
      'isBought': isBought,
      'unit': unit,
    };
  }

  factory GroceryItem.fromMap(Map<String, dynamic> map) {
    return GroceryItem(
      id: map['id'],
      name: map['name'],
      quantity: map['quantity'] ?? 1,
      cost: (map['cost'] ?? 0.0).toDouble(),
      imageUrl: map['imageUrl'],
      isBought: map['isBought'] ?? false,
      unit: map['unit'] ?? 'Unidad',
    );
  }

  GroceryItem copyWith({
    String? name,
    int? quantity,
    double? cost,
    String? imageUrl,
    bool? isBought,
    String? unit,
  }) {
    return GroceryItem(
      id: id,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      cost: cost ?? this.cost,
      imageUrl: imageUrl ?? this.imageUrl,
      isBought: isBought ?? this.isBought,
      unit: unit ?? this.unit,
    );
  }
}
