import 'dart:convert';
import 'package:http/http.dart' as http;

class DemandForecastService {
  static const String baseUrl = 'http://192.168.29.6:5001';
  
  // Test connection to ML service with timeout
  Future<bool> testConnection() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/health'),
      ).timeout(const Duration(seconds: 2));
      return response.statusCode == 200;
    } catch (e) {
      print('⚠️ ML Service offline: $e');
      return false;
    }
  }

  // Generate sample data for testing
  Future<List<Map<String, dynamic>>?> generateSampleData(int records) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/generate-sample'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'records': records}),
      ).timeout(const Duration(seconds: 3));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return List<Map<String, dynamic>>.from(data['data']);
      }
    } catch (e) {
      print('⚠️ Sample generation failed (offline): $e');
    }
    return null;
  }

  // Train model with sales data
  Future<bool> trainModel(List<Map<String, dynamic>> salesData) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/train'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'sales_data': salesData}),
      ).timeout(const Duration(seconds: 5));
      
      return response.statusCode == 200;
    } catch (e) {
      print('⚠️ Training failed (offline): $e');
      return false;
    }
  }

  // Predict demand for a product
  Future<Map<String, dynamic>?> predictDemand({
    required String productId,
    required String productName,
    required String category,
    required int currentStock,
    required List<Map<String, dynamic>> salesHistory,
    int days = 7,
  }) async {
    try {
      final formattedHistory = salesHistory.map((sale) {
        return {
          'date': sale['date'],
          'product_id': productId,
          'product_name': productName,
          'category': category,
          'quantity': sale['quantity'],
        };
      }).toList();

      final response = await http.post(
        Uri.parse('$baseUrl/predict'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'product_history': formattedHistory,
          'days': days,
          'current_stock': currentStock,
        }),
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
    } catch (e) {
      print('⚠️ Prediction failed (offline): $e');
    }
    return null;
  }
}