import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:grocery_inventory_new/services/demand_forecast_service.dart';


void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Grocery Inventory',
      theme: ThemeData(
        primarySwatch: Colors.green,
        useMaterial3: true,
      ),
      home: const HomePage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _selectedIndex = 0;
  
  final List<Widget> _pages = [
    const InventoryPage(),
    const SalesPage(),
    const ReportsPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Grocery Shop Manager'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _pages[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.inventory),
            label: 'Inventory',
          ),
          NavigationDestination(
            icon: Icon(Icons.shopping_cart),
            label: 'Sales',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart),
            label: 'Reports',
          ),
        ],
      ),
    );
  }
}

// ==================== INVENTORY PAGE WITH ML INTEGRATION ====================
class InventoryPage extends StatefulWidget {
  const InventoryPage({super.key});

  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage> {
  List<Map<String, dynamic>> products = [];
  final TextEditingController searchController = TextEditingController();
  late SharedPreferences _prefs;
  static const String _productsKey = 'products';

  // ✅ ML TESTING METHOD
  Future<void> _testMLConnection() async {
    final service = DemandForecastService();
    final isConnected = await service.testConnection();
    
    if (!mounted) return;
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isConnected 
            ? '✅ ML Service Connected!' 
            : '❌ ML Service Connection Failed'),
        backgroundColor: isConnected ? Colors.green : Colors.red,
        duration: Duration(seconds: 3),
      ),
    );
    
    if (isConnected) {
      // If connected, try to generate sample data
      final sampleData = await service.generateSampleData(50);
      if (sampleData != null) {
        print('✅ Generated ${sampleData.length} sample records');
        
        // Train with sample data
        final trained = await service.trainModel(sampleData);
        if (trained && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ Model trained with sample data!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    }
  }

  // ✅ MAIN PREDICTION METHOD WITH OFFLINE FALLBACK
  Future<void> _showDemandPrediction(Map<String, dynamic> product) async {
    final service = DemandForecastService();
    
    // Show loading dialog
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(),
      ),
    );
    
    // Check if ML service is available
    final isConnected = await service.testConnection();
    
    if (!mounted) return;
    Navigator.pop(context); // Close loading dialog
    
    if (isConnected) {
      // ML is online - use ML prediction
      await _showMLPrediction(product);
    } else {
      // ML is offline - show simple rule-based prediction
      _showSimplePrediction(product);
    }
  }

  // ✅ ML-BASED PREDICTION (Online)
  Future<void> _showMLPrediction(Map<String, dynamic> product) async {
    final service = DemandForecastService();
    
    try {
      // Create sample sales history for this product
      final salesHistory = List.generate(30, (index) {
        return {
          'date': DateTime.now().subtract(Duration(days: 30 - index)).toIso8601String(),
          'quantity': 5 + (index % 10), // Sample sales data
        };
      });
      
      // Show loading dialog
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );
      
      print('📊 Requesting ML prediction for: ${product['name']}');
      print('📦 Current stock: ${product['stock']}');
      
      // Always use 'Other' for all grocery items
      String category = 'Other';
      
      final prediction = await service.predictDemand(
        productId: product['id'].toString(),
        productName: product['name'],
        category: category,
        currentStock: product['stock'] ?? 0,
        salesHistory: salesHistory,
        days: 7,
      );
      
      if (!mounted) return;
      Navigator.pop(context); // Close loading dialog
      
      if (prediction != null) {
        print('✅ ML Prediction received successfully');
        _showPredictionDialog(product, prediction);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ML prediction failed, using basic calculation'),
            backgroundColor: Colors.orange,
          ),
        );
        _showSimplePrediction(product);
      }
    } catch (e) {
      print('❌ Error in ML prediction: $e');
      if (mounted) {
        Navigator.pop(context); // Close loading dialog
        _showSimplePrediction(product);
      }
    }
  }

  // ✅ SIMPLE RULE-BASED PREDICTION (Offline Fallback)
  void _showSimplePrediction(Map<String, dynamic> product) {
    int currentStock = product['stock'] ?? 0;
    String productName = product['name'];
    
    // Simple rule-based logic
    String status;
    Color statusColor;
    String recommendation;
    String icon;
    
    if (currentStock <= 0) {
      status = 'OUT OF STOCK';
      statusColor = Colors.red;
      recommendation = 'URGENT: Order immediately!';
      icon = '❌';
    } else if (currentStock < 10) {
      status = 'CRITICAL LOW STOCK';
      statusColor = Colors.red;
      recommendation = 'Order within 2-3 days';
      icon = '⚠️';
    } else if (currentStock < 20) {
      status = 'LOW STOCK';
      statusColor = Colors.orange;
      recommendation = 'Plan to order soon';
      icon = '⚠️';
    } else if (currentStock < 30) {
      status = 'MODERATE STOCK';
      statusColor = Colors.blue;
      recommendation = 'Stock is adequate';
      icon = '✓';
    } else {
      status = 'GOOD STOCK';
      statusColor = Colors.green;
      recommendation = 'No action needed';
      icon = '✅';
    }
    
    // Calculate estimated days remaining based on product type
    int estimatedDailyUsage = _getEstimatedDailyUsage(productName);
    int estimatedDaysRemaining = (currentStock / estimatedDailyUsage).round();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Text('$icon '),
            Expanded(child: Text(productName, overflow: TextOverflow.ellipsis)),
          ],
        ),
        content: Container(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: statusColor),
                ),
                child: Column(
                  children: [
                    Text(
                      status,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Current Stock: $currentStock units',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 16),
              
              // Stock Information
              _buildInfoRow('Estimated daily usage:', '$estimatedDailyUsage units'),
              _buildInfoRow('Days remaining:', '$estimatedDaysRemaining days'),
              
              const Divider(height: 24),
              
              // Recommendation
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '📋 Recommendation:',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(recommendation),
                    if (currentStock < 20)
                      Text('Suggested order: ${_calculateSuggestedOrder(currentStock, productName)} units'),
                  ],
                ),
              ),
              
              const SizedBox(height: 12),
              
              // Offline notice
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, size: 16, color: Colors.grey),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'ML service offline - showing basic stock status',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          if (currentStock < 20)
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Added to order list: ${_calculateSuggestedOrder(currentStock, productName)} units of $productName'),
                    backgroundColor: Colors.green,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
              ),
              child: const Text('Create Order'),
            ),
        ],
      ),
    );
  }

  // Helper method to build info rows
  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  // Helper to estimate daily usage based on product type
  int _getEstimatedDailyUsage(String productName) {
    String name = productName.toLowerCase();
    if (name.contains('milk') || name.contains('bread')) {
      return 2; // Daily essentials
    } else if (name.contains('rice') || name.contains('dal') || name.contains('sugar')) {
      return 1; // Weekly groceries
    } else if (name.contains('oil') || name.contains('salt')) {
      return 1; // Monthly items
    } else {
      return 1; // Default
    }
  }

  // Helper to calculate suggested order quantity
  int _calculateSuggestedOrder(int currentStock, String productName) {
    int dailyUsage = _getEstimatedDailyUsage(productName);
    int targetStock = 30; // Target 30 days of stock
    int suggested = (targetStock * dailyUsage) - currentStock;
    return suggested > 0 ? suggested : 10; // Minimum order 10 units
  }

  // ✅ Original ML Prediction Dialog (kept for when ML is online)
  void _showPredictionDialog(Map<String, dynamic> product, Map<String, dynamic> prediction) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('📊 Demand Forecast: ${product['name']}'),
        content: Container(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Next 7 days forecast:',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              ...List.generate(prediction['predictions'].length, (i) {
                final day = prediction['predictions'][i];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Day ${day['day']} (${day['date']}):'),
                      Text('${day['predicted_demand']} units',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                );
              }),
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total:', style: TextStyle(fontWeight: FontWeight.bold)),
                  Text('${prediction['total_predicted']} units',
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Daily avg:'),
                  Text('${prediction['avg_daily']} units'),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: prediction['reorder_recommendation']['should_reorder'] 
                      ? Colors.orange.shade50 
                      : Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: prediction['reorder_recommendation']['should_reorder'] 
                        ? Colors.orange 
                        : Colors.green,
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          prediction['reorder_recommendation']['should_reorder']
                              ? Icons.warning
                              : Icons.check_circle,
                          color: prediction['reorder_recommendation']['should_reorder']
                              ? Colors.orange
                              : Colors.green,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          prediction['reorder_recommendation']['should_reorder']
                              ? '⚠️ Reorder Recommended'
                              : '✅ Stock OK',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: prediction['reorder_recommendation']['should_reorder']
                                ? Colors.orange
                                : Colors.green,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text('Days until out: ${prediction['reorder_recommendation']['days_until_out']}'),
                    if (prediction['reorder_recommendation']['should_reorder'])
                      Text('Suggested order: ${prediction['reorder_recommendation']['suggested_order']} units',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    Text('Confidence: ${prediction['reorder_recommendation']['confidence']}',
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          if (prediction['reorder_recommendation']['should_reorder'])
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Suggested ${prediction['reorder_recommendation']['suggested_order']} units of ${product['name']}'),
                    backgroundColor: Colors.green,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
              ),
              child: const Text('Create Order'),
            ),
        ],
      ),
    );
  }

  // Simplified helper method - always returns 'Other' for grocery items
  String _getCategoryFromName(String name) {
    return 'Other';
  }

  @override
  void initState() {
    super.initState();
    _initPrefs();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> _initPrefs() async {
    _prefs = await SharedPreferences.getInstance();
    if (mounted) {
      _loadProducts();
    }
  }

  Future<void> _loadProducts() async {
    String? productsString = _prefs.getString(_productsKey);
    
    if (productsString != null) {
      List<dynamic> productsList = jsonDecode(productsString);
      if (mounted) {
        setState(() {
          products = productsList.map((item) {
            var product = Map<String, dynamic>.from(item);
            // Force category to 'Other' for all grocery items
            product['category'] = 'Other';
            return product;
          }).toList();
        });
        
        // Save the updated products with correct categories
        _saveProducts(products);
      }
    } else {
      List<Map<String, dynamic>> sampleProducts = [
        {
          'id': '1',
          'name': 'Rice',
          'price': 60.0,
          'expiry': '2024-12-31',
          'stock': 50,
          'image': null,
          'category': 'Other',
        },
        {
          'id': '2',
          'name': 'Dal',
          'price': 120.0,
          'expiry': '2024-10-15',
          'stock': 30,
          'image': null,
          'category': 'Other',
        },
        {
          'id': '3',
          'name': 'Sugar',
          'price': 45.0,
          'expiry': '2025-01-20',
          'stock': 25,
          'image': null,
          'category': 'Other',
        },
        {
          'id': '4',
          'name': 'Salt',
          'price': 20.0,
          'expiry': '2026-03-25',
          'stock': 20,
          'image': null,
          'category': 'Other',
        },
        {
          'id': '5',
          'name': 'Oil',
          'price': 110.0,
          'expiry': '2025-06-15',
          'stock': 15,
          'image': null,
          'category': 'Other',
        },
      ];
      
      await _saveProducts(sampleProducts);
      if (mounted) {
        setState(() {
          products = sampleProducts;
        });
      }
    }
  }

  Future<void> _saveProducts(List<Map<String, dynamic>> updatedProducts) async {
    String jsonString = jsonEncode(updatedProducts);
    await _prefs.setString(_productsKey, jsonString);
  }

  String _generateId() {
    return DateTime.now().millisecondsSinceEpoch.toString();
  }

  @override
  Widget build(BuildContext context) {
    List<Map<String, dynamic>> filteredProducts = products.where((product) {
      if (searchController.text.isEmpty) return true;
      return product['name'].toLowerCase().contains(searchController.text.toLowerCase());
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventory'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: ElevatedButton(
              onPressed: _testMLConnection,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text('Test ML'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: searchController,
              decoration: InputDecoration(
                hintText: 'Search products...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey[100],
              ),
              onChanged: (value) => setState(() {}),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(8),
              itemCount: filteredProducts.length,
              itemBuilder: (context, index) {
                final product = filteredProducts[index];
                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(12),
                    leading: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: Colors.green[100],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: product['image'] != null && product['image'].toString().isNotEmpty
                          ? Image.file(File(product['image']), fit: BoxFit.cover)
                          : const Icon(Icons.inventory, size: 40, color: Colors.green),
                    ),
                    title: Text(
                      product['name'],
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        Text('Price: ₹${product['price']}'),
                        Text('Expiry: ${product['expiry']}'),
                        Text('Stock: ${product['stock']} units'),
                        Text('Category: Other',
                          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                        ),
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.analytics, color: Colors.blue),
                          onPressed: () => _showDemandPrediction(product),
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.green),
                          onPressed: () {
                            _showAddEditProductDialog(product: product);
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () {
                            _showDeleteConfirmation(product);
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddEditProductDialog(),
        label: const Text('Add Product'),
        icon: const Icon(Icons.add),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _showDeleteConfirmation(Map<String, dynamic> product) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Product'),
        content: Text('Are you sure you want to delete ${product['name']}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              setState(() {
                products.remove(product);
              });
              await _saveProducts(products);
              if (mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${product['name']} deleted successfully')),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showAddEditProductDialog({Map<String, dynamic>? product}) {
    final isEdit = product != null;
    final nameController = TextEditingController(text: product?['name']);
    final priceController = TextEditingController(text: product?['price']?.toString());
    final stockController = TextEditingController(text: product?['stock']?.toString());
    final expiryController = TextEditingController(text: product?['expiry']);
    String selectedCategory = 'Other';
    String? imagePath = product?['image'];

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text(isEdit ? 'Edit Product' : 'Add New Product'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Product Name',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: priceController,
                      decoration: const InputDecoration(
                        labelText: 'Price (₹)',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: stockController,
                      decoration: const InputDecoration(
                        labelText: 'Stock Quantity',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: expiryController,
                      decoration: const InputDecoration(
                        labelText: 'Expiry Date (YYYY-MM-DD)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade400),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.category, size: 20, color: Colors.green),
                          const SizedBox(width: 8),
                          const Text('Category: ', style: TextStyle(fontWeight: FontWeight.bold)),
                          Text('Other (Grocery)'),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 20),
                    
                    Builder(
                      builder: (context) {
                        final localImagePath = imagePath;
                        if (localImagePath != null && localImagePath.isNotEmpty) {
                          return Column(
                            children: [
                              Container(
                                height: 100,
                                width: 100,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  image: DecorationImage(
                                    image: FileImage(File(localImagePath)),
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                    
                    ElevatedButton.icon(
                      onPressed: () async {
                        final ImagePicker picker = ImagePicker();
                        final XFile? image = await picker.pickImage(source: ImageSource.camera);
                        if (image != null && mounted) {
                          setState(() {
                            imagePath = image.path;
                          });
                        }
                      },
                      icon: const Icon(Icons.camera_alt),
                      label: const Text('Take Photo'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (nameController.text.isEmpty ||
                        priceController.text.isEmpty ||
                        stockController.text.isEmpty ||
                        expiryController.text.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Please fill all fields')),
                      );
                      return;
                    }

                    Map<String, dynamic> newProduct = {
                      'id': isEdit ? product!['id'] : _generateId(),
                      'name': nameController.text,
                      'price': double.parse(priceController.text),
                      'stock': int.parse(stockController.text),
                      'expiry': expiryController.text,
                      'image': imagePath,
                      'category': 'Other',
                    };

                    if (mounted) {
                      setState(() {
                        if (isEdit) {
                          int index = products.indexWhere((p) => p['id'] == product!['id']);
                          if (index != -1) {
                            products[index] = newProduct;
                          }
                        } else {
                          products.add(newProduct);
                        }
                      });
                    }

                    await _saveProducts(products);
                    
                    if (mounted) {
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(isEdit ? 'Product updated successfully' : 'Product added successfully'),
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                  child: Text(isEdit ? 'Update' : 'Add'),
                ),
              ],
            );
          }
        );
      },
    );
  }
}

// ==================== SALES PAGE ====================
class SalesPage extends StatefulWidget {
  const SalesPage({super.key});

  @override
  State<SalesPage> createState() => _SalesPageState();
}

class _SalesPageState extends State<SalesPage> {
  List<Map<String, dynamic>> cart = [];
  double totalAmount = 0;
  List<Map<String, dynamic>> availableProducts = [];

  @override
  void initState() {
    super.initState();
    _loadInventoryProducts();
  }

  Future<void> _loadInventoryProducts() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? productsString = prefs.getString('products');
    
    if (productsString != null) {
      List<dynamic> productsList = jsonDecode(productsString);
      if (mounted) {
        setState(() {
          availableProducts = productsList.map((item) => Map<String, dynamic>.from(item)).toList();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          flex: 2,
          child: Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Available Products',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: availableProducts.isEmpty
                      ? const Center(
                          child: Text(
                            'No products available. Add products in Inventory first.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey),
                          ),
                        )
                      : GridView.builder(
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 1.5,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                          ),
                          itemCount: availableProducts.length,
                          itemBuilder: (context, index) {
                            final product = availableProducts[index];
                            return Card(
                              child: InkWell(
                                onTap: () {
                                  if (product['stock'] > 0) {
                                    setState(() {
                                      int existingIndex = cart.indexWhere(
                                        (item) => item['name'] == product['name']
                                      );
                                      
                                      if (existingIndex != -1) {
                                        cart[existingIndex]['quantity']++;
                                      } else {
                                        cart.add({
                                          'name': product['name'],
                                          'price': product['price'],
                                          'quantity': 1,
                                        });
                                      }
                                      _calculateTotal();
                                    });
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('${product['name']} is out of stock'),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                  }
                                },
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      product['name'],
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                    Text('₹${product['price']}'),
                                    Text(
                                      'Stock: ${product['stock']}',
                                      style: TextStyle(
                                        color: product['stock'] > 0 ? Colors.green : Colors.red,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
        const Divider(thickness: 2),
        Expanded(
          flex: 1,
          child: Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Current Sale',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: cart.isEmpty
                      ? const Center(
                          child: Text(
                            'Tap products to add to cart',
                            style: TextStyle(color: Colors.grey),
                          ),
                        )
                      : ListView.builder(
                          itemCount: cart.length,
                          itemBuilder: (context, index) {
                            final item = cart[index];
                            return ListTile(
                              title: Text(item['name']),
                              subtitle: Text('₹${item['price']} × ${item['quantity']}'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.remove_circle, color: Colors.red),
                                    onPressed: () {
                                      setState(() {
                                        if (item['quantity'] > 1) {
                                          item['quantity']--;
                                        } else {
                                          cart.removeAt(index);
                                        }
                                        _calculateTotal();
                                      });
                                    },
                                  ),
                                  Text('${item['quantity']}'),
                                  IconButton(
                                    icon: const Icon(Icons.add_circle, color: Colors.green),
                                    onPressed: () {
                                      setState(() {
                                        item['quantity']++;
                                        _calculateTotal();
                                      });
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total:',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '₹${totalAmount.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: cart.isEmpty
                        ? null
                        : () {
                            _completeSale();
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: const Text(
                      'Complete Sale',
                      style: TextStyle(fontSize: 18),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _calculateTotal() {
    totalAmount = 0;
    for (var item in cart) {
      totalAmount += item['price'] * item['quantity'];
    }
  }

  void _completeSale() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sale Completed'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 60),
            const SizedBox(height: 10),
            Text('Total Amount: ₹${totalAmount.toStringAsFixed(2)}'),
            const SizedBox(height: 5),
            Text('Items Sold: ${cart.length}'),
            const SizedBox(height: 5),
            Text('Date: ${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())}'),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () async {
              SharedPreferences prefs = await SharedPreferences.getInstance();
              String? productsString = prefs.getString('products');
              
              if (productsString != null) {
                List<Map<String, dynamic>> allProducts = 
                    (jsonDecode(productsString) as List)
                    .map((item) => Map<String, dynamic>.from(item))
                    .toList();
                
                for (var soldItem in cart) {
                  int productIndex = allProducts.indexWhere(
                    (p) => p['name'] == soldItem['name']
                  );
                  
                  if (productIndex != -1) {
                    allProducts[productIndex]['stock'] -= soldItem['quantity'];
                  }
                }
                
                await prefs.setString('products', jsonEncode(allProducts));
              }
              
              if (mounted) {
                setState(() {
                  cart.clear();
                  totalAmount = 0;
                });
              }
              
              await _loadInventoryProducts();
              
              if (mounted) {
                Navigator.pop(context);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

// ==================== REPORTS PAGE ====================
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  int totalProducts = 0;
  int lowStockCount = 0;
  int expiringSoonCount = 0;

  @override
  void initState() {
    super.initState();
    _loadReportData();
  }

  Future<void> _loadReportData() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? productsString = prefs.getString('products');
    
    if (productsString != null) {
      List<dynamic> productsList = jsonDecode(productsString);
      List<Map<String, dynamic>> products = 
          productsList.map((item) => Map<String, dynamic>.from(item)).toList();
      
      if (mounted) {
        setState(() {
          totalProducts = products.length;
          lowStockCount = products.where((p) => p['stock'] < 10).length;
          
          DateTime now = DateTime.now();
          expiringSoonCount = products.where((p) {
            try {
              DateTime expiryDate = DateTime.parse(p['expiry']);
              int daysUntilExpiry = expiryDate.difference(now).inDays;
              return daysUntilExpiry <= 30 && daysUntilExpiry >= 0;
            } catch (e) {
              return false;
            }
          }).length;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: RefreshIndicator(
        onRefresh: _loadReportData,
        child: ListView(
          children: [
            const Text(
              'Inventory Summary',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    _buildReportRow('Total Products:', totalProducts.toString(), Icons.inventory),
                    const Divider(),
                    _buildReportRow('Low Stock (<10):', lowStockCount.toString(), Icons.warning),
                    const Divider(),
                    _buildReportRow('Expiring Soon:', expiringSoonCount.toString(), Icons.event),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Recent Sales',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            ...List.generate(5, (index) {
              return Card(
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Colors.green,
                    child: Icon(Icons.receipt, color: Colors.white),
                  ),
                  title: Text('Sale #${index + 1}'),
                  subtitle: Text(DateFormat('yyyy-MM-dd HH:mm').format(
                    DateTime.now().subtract(Duration(hours: index * 2)),
                  )),
                  trailing: Text(
                    '₹${(index + 1) * 250}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.green,
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildReportRow(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, color: Colors.green),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(fontSize: 16)),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.green,
            ),
          ),
        ],
      ),
    );
  }
}