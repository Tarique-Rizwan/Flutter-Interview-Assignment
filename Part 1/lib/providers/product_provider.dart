import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/product.dart';
import '../services/api_service.dart';

class ProductProvider with ChangeNotifier {
  final ApiService _apiService = ApiService();
  static const String wishlistKey = 'wishlist_ids';

  List<Product> _products = [];
  List<String> _categories = ['All'];
  Set<int> _wishlistIds = {};

  bool _isLoading = false;
  bool _isFetchingMore = false;
  bool _hasMore = true;
  int _skip = 0;
  final int _limit = 10;

  String? _searchQuery;
  String _selectedCategory = 'All';

  // Getters
  List<Product> get products => _products;
  List<String> get categories => _categories;
  bool get isLoading => _isLoading;
  bool get isFetchingMore => _isFetchingMore;
  bool get hasMore => _hasMore;
  String get selectedCategory => _selectedCategory;

  ProductProvider() {
    _init();
  }

  Future<void> _init() async {
    await loadWishlist();
    await fetchCategories();
    await fetchProducts();
  }

  Future<void> fetchProducts({bool refresh = false}) async {
    if (refresh) {
      _skip = 0;
      _hasMore = true;
      _products.clear();
      _isLoading = true;
      notifyListeners();
    } else {
      if (!_hasMore || _isFetchingMore) return;
      _isFetchingMore = true;
      notifyListeners();
    }

    try {
      final newProducts = await _apiService.fetchProducts(
        limit: _limit,
        skip: _skip,
        searchQuery: _searchQuery,
        category: _selectedCategory == 'All' ? null : _selectedCategory,
      );

      if (newProducts.length < _limit) {
        _hasMore = false; // Reached the end of pagination
      }

      _products.addAll(newProducts);
      _skip += _limit;
    } catch (e) {
      debugPrint("Error fetching products: $e");
    } finally {
      _isLoading = false;
      _isFetchingMore = false;
      notifyListeners();
    }
  }

  Future<void> fetchCategories() async {
    final fetchedCategories = await _apiService.fetchCategories();
    _categories = ['All', ...fetchedCategories];
    notifyListeners();
  }

  // --- Filtering & Searching Actions ---

  void search(String query) {
    _searchQuery = query;
    _selectedCategory = 'All'; // Reset category when searching
    fetchProducts(refresh: true);
  }

  void setCategory(String category) {
    _selectedCategory = category;
    _searchQuery = null; // Reset search when filtering by category
    fetchProducts(refresh: true);
  }

  // --- Bonus: Wishlist Logic (Local Storage) ---

  bool isFavorite(int productId) => _wishlistIds.contains(productId);

  Future<void> loadWishlist() async {
    final prefs = await SharedPreferences.getInstance();
    final List<String>? stored = prefs.getStringList(wishlistKey);
    if (stored != null) {
      _wishlistIds = stored.map(int.parse).toSet();
      notifyListeners();
    }
  }

  Future<void> toggleWishlist(int productId) async {
    if (_wishlistIds.contains(productId)) {
      _wishlistIds.remove(productId);
    } else {
      _wishlistIds.add(productId);
    }
    notifyListeners();

    // Persist to local storage
    final prefs = await SharedPreferences.getInstance();
    final stringList = _wishlistIds.map((id) => id.toString()).toList();
    await prefs.setStringList(wishlistKey, stringList);
  }
}
