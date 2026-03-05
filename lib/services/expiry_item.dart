class ExpiryItem {
  final String id;
  final String name;
  final DateTime expiryDate;
  final String? category;
  final String? imagePath;
  final bool notificationsEnabled;

  ExpiryItem({
    required this.id,
    required this.name,
    required this.expiryDate,
    this.category,
    this.imagePath,
    this.notificationsEnabled = true,
  });

  bool get isExpired => expiryDate.isBefore(DateTime.now());
  int get daysUntilExpiry => expiryDate.difference(DateTime.now()).inDays;

  String get statusMessage {
    if (isExpired) {
      return 'Expired ${-daysUntilExpiry} days ago';
    } else if (daysUntilExpiry == 0) {
      return 'Expires today!';
    } else if (daysUntilExpiry == 1) {
      return 'Expires tomorrow';
    } else {
      return '$daysUntilExpiry days remaining';
    }
  }

  String get urgencyColor {
    if (isExpired) return 'red';
    if (daysUntilExpiry <= 3) return 'orange';
    if (daysUntilExpiry <= 7) return 'yellow';
    return 'green';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'expiryDate': expiryDate.toIso8601String(),
    'category': category,
    'imagePath': imagePath,
    'notificationsEnabled': notificationsEnabled,
  };

  factory ExpiryItem.fromJson(Map<String, dynamic> json) => ExpiryItem(
    id: json['id'],
    name: json['name'],
    expiryDate: DateTime.parse(json['expiryDate']),
    category: json['category'],
    imagePath: json['imagePath'],
    notificationsEnabled: json['notificationsEnabled'] ?? true,
  );

  @override
  String toString() {
    return 'ExpiryItem(id: $id, name: $name, expiryDate: $expiryDate, daysLeft: $daysUntilExpiry)';
  }
}
