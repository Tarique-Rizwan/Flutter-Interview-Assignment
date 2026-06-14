import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/product.dart';

class ApiService {
  static const String baseUrl = 'https://dummyjson.com/products';
  static const String cacheKey = 'offline_products_cache';

  /// Fetches products from API or fallback to Cache.
  Future<List<Product>> fetchProducts({
    int limit = 10,
    int skip = 0,
    String? searchQuery,
    String? category,
  }) async {
    String url = '$baseUrl?limit=$limit&skip=$skip';

    // Route to proper endpoint based on search or filter
    if (searchQuery != null && searchQuery.isNotEmpty) {
      url = '$baseUrl/search?q=$searchQuery&limit=$limit&skip=$skip';
    } else if (category != null && category != 'All') {
      url = '$baseUrl/category/$category?limit=$limit&skip=$skip';
    }

    try {
      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List<dynamic> productsJson = data['products'];
        List<Product> products = productsJson
            .map((j) => Product.fromJson(j))
            .toList();

        // Bonus: Offline Caching (Cache only the first page of default results)
        if (skip == 0 && searchQuery == null && category == null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(cacheKey, response.body);
        }

        return products;
      } else {
        throw Exception('Failed to load products');
      }
    } catch (e) {
      // Fallback: If network fails and we requested the first page, check cache
      if (skip == 0) {
        return _getOfflineProducts();
      }
      throw Exception('Network error and no cache available for this query.');
    }
  }

  /// Fetches available categories for the filter dropdown
  Future<List<String>> fetchCategories() async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/categories'));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        // DummyJSON API changed format recently; checking if it's a list of maps or strings
        if (data.isNotEmpty && data.first is Map) {
          return data.map((e) => e['slug'].toString()).toList();
        }
        return data.map((e) => e.toString()).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<List<Product>> _getOfflineProducts() async {
    final prefs = await SharedPreferences.getInstance();
    final cachedData = prefs.getString(cacheKey);
    if (cachedData != null) {
      final data = json.decode(cachedData);
      final List<dynamic> productsJson = data['products'];
      return productsJson.map((json) => Product.fromJson(json)).toList();
    }
    throw Exception('No offline cache available');
  }
}
