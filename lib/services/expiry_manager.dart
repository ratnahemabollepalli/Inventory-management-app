// import 'dart:convert';
// import 'package:shared_preferences/shared_preferences.dart';
// import '../models/expiry_item.dart';
// import 'notification_service.dart';

// class ExpiryManager {
//   static final ExpiryManager _instance = ExpiryManager._internal();
//   factory ExpiryManager() => _instance;
//   ExpiryManager._internal();

//   final List<ExpiryItem> _items = [];
//   final NotificationService _notifications = NotificationService();

//   // Initialize the manager
//   Future<void> initialize() async {
//     await loadItems();
//   }

//   // Load items from storage
//   Future<void> loadItems() async {
//     try {
//       final prefs = await SharedPreferences.getInstance();
//       final String? itemsJson = prefs.getString('expiry_items');

//       if (itemsJson != null && itemsJson.isNotEmpty) {
//         final List<dynamic> decoded = json.decode(itemsJson);
//         _items.clear();
//         _items.addAll(decoded.map((item) => ExpiryItem.fromJson(item)));
//         print('✅ Loaded ${_items.length} items from storage');
//       } else {
//         print('📭 No items found in storage');
//       }

//       // Reschedule all notifications on app start
//       await _rescheduleAllNotifications();
//     } catch (e) {
//       print('❌ Error loading items: $e');
//     }
//   }

//   // Save items to storage
//   Future<void> _saveItems() async {
//     try {
//       final prefs = await SharedPreferences.getInstance();
//       final String encoded = json.encode(_items.map((i) => i.toJson()).toList());
//       final bool saved = await prefs.setString('expiry_items', encoded);

//       if (saved) {
//         print('✅ Saved ${_items.length} items to storage');
//       } else {
//         print('❌ Failed to save items');
//       }
//     } catch (e) {
//       print('❌ Error saving items: $e');
//     }
//   }

//   // Get all items
//   List<ExpiryItem> get items => List.unmodifiable(_items);

//   // Get item count
//   int get itemCount => _items.length;

//   // Add new item
//   Future<void> addItem(ExpiryItem item) async {
//     _items.add(item);
//     await _saveItems();

//     // Schedule notifications for this item
//     if (item.notificationsEnabled) {
//       await _notifications.scheduleMultipleReminders(
//         baseId: item.id.hashCode,
//         itemName: item.name,
//         expiryDate: item.expiryDate,
//       );
//     }

//     print('✅ Added item: ${item.name}');
//   }

//   // Add multiple items at once
//   Future<void> addItems(List<ExpiryItem> newItems) async {
//     _items.addAll(newItems);
//     await _saveItems();

//     for (var item in newItems) {
//       if (item.notificationsEnabled) {
//         await _notifications.scheduleMultipleReminders(
//           baseId: item.id.hashCode,
//           itemName: item.name,
//           expiryDate: item.expiryDate,
//         );
//       }
//     }

//     print('✅ Added ${newItems.length} items');
//   }

//   // Update existing item
//   Future<void> updateItem(String id, ExpiryItem updatedItem) async {
//     final index = _items.indexWhere((item) => item.id == id);
//     if (index != -1) {
//       // Cancel old notifications for this item
//       await _notifications.cancelAll();

//       // Update item
//       _items[index] = updatedItem;
//       await _saveItems();

//       // Reschedule notifications for all items
//       await _rescheduleAllNotifications();

//       print('✅ Updated item: ${updatedItem.name}');
//     }
//   }

//   // Delete item
//   Future<void> deleteItem(String id) async {
//     final item = _items.firstWhere((item) => item.id == id);
//     _items.removeWhere((item) => item.id == id);
//     await _saveItems();
//     await _notifications.cancelAll();
//     await _rescheduleAllNotifications(); // Reschedule remaining items

//     print('✅ Deleted item: ${item.name}');
//   }

//   // Delete all items
//   Future<void> deleteAllItems() async {
//     _items.clear();
//     await _saveItems();
//     await _notifications.cancelAll();
//     print('✅ Deleted all items');
//   }

//   // Get item by ID
//   ExpiryItem? getItemById(String id) {
//     try {
//       return _items.firstWhere((item) => item.id == id);
//     } catch (e) {
//       return null;
//     }
//   }

//   // Reschedule all notifications
//   Future<void> _rescheduleAllNotifications() async {
//     await _notifications.cancelAll();

//     for (var item in _items) {
//       if (item.notificationsEnabled && !item.isExpired) {
//         await _notifications.scheduleMultipleReminders(
//           baseId: item.id.hashCode,
//           itemName: item.name,
//           expiryDate: item.expiryDate,
//         );
//       }
//     }
//   }

//   // Get items expiring soon (within next X days)
//   List<ExpiryItem> getItemsExpiringSoon(int daysThreshold) {
//     final now = DateTime.now();
//     return _items.where((item) {
//       final daysLeft = item.daysUntilExpiry;
//       return daysLeft >= 0 && daysLeft <= daysThreshold;
//     }).toList();
//   }

//   // Get expired items
//   List<ExpiryItem> getExpiredItems() {
//     return _items.where((item) => item.isExpired).toList();
//   }

//   // Get fresh items (not expiring soon)
//   List<ExpiryItem> getFreshItems() {
//     return _items.where((item) =>
//       !item.isExpired && item.daysUntilExpiry > 7
//     ).toList();
//   }

//   // Get items by category
//   List<ExpiryItem> getItemsByCategory(String category) {
//     return _items.where((item) => item.category == category).toList();
//   }

//   // Check and send immediate notifications for urgent items
//   Future<void> checkUrgentItems() async {
//     final urgentItems = getItemsExpiringSoon(3);

//     for (var item in urgentItems) {
//       await _notifications.showNotification(
//         id: item.id.hashCode,
//         title: '⚠️ Urgent: ${item.name} expiring soon',
//         body: 'Expires in ${item.daysUntilExpiry} days!',
//         payload: item.id,
//       );
//     }
//   }

//   // Get statistics
//   Map<String, dynamic> getStatistics() {
//     int total = _items.length;
//     int expired = getExpiredItems().length;
//     int expiringSoon = getItemsExpiringSoon(7).length;
//     int fresh = getFreshItems().length;

//     return {
//       'total': total,
//       'expired': expired,
//       'expiringSoon': expiringSoon,
//       'fresh': fresh,
//     };
//   }

//   // Search items by name
//   List<ExpiryItem> searchItems(String query) {
//     if (query.isEmpty) return items;
//     return _items.where((item) =>
//       item.name.toLowerCase().contains(query.toLowerCase())
//     ).toList();
//   }
// }
