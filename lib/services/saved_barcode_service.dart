// =============================================================================
// Note Counter Pro - Saved Barcode Service
// =============================================================================
// Generates and persists app-generated in-store barcodes (EAN-13, prefix
// '2' + mod-10 checksum — never collides with a real product barcode).
//
// Two sources of saved barcodes:
//   1. 🎲 Generate button in Add Product form (auto-saved)
//   2. Save button in Barcode Generator screen (explicit)
//
// Storage: SharedPreferences JSON list (same pattern as SavedUpiService).
//
// generateUnique() checks both the saved list AND the existing product
// barcodes (passed in by the caller) so a generated code is never a
// duplicate of anything the shop already uses.
// =============================================================================

import 'dart:math';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/saved_barcode.dart';

class SavedBarcodeService {
  static const String _prefsKey = 'saved_barcodes';

  static final SavedBarcodeService _instance = SavedBarcodeService._();
  factory SavedBarcodeService() => _instance;
  SavedBarcodeService._();

  List<SavedBarcode> _barcodes = [];
  final Random _random = Random();

  List<SavedBarcode> get all => List.unmodifiable(_barcodes);

  /// Load saved barcodes from SharedPreferences.
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List;
        _barcodes = list
            .map((e) => SavedBarcode.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      debugPrint('SavedBarcodeService: loaded ${_barcodes.length} barcodes');
    } catch (e) {
      debugPrint('SavedBarcodeService init failed: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // EAN-13 generation (in-store range)
  // ---------------------------------------------------------------------------

  /// Compute the EAN-13 check digit (mod-10) for a 12-digit prefix.
  /// Standard GS1: odd positions (1st, 3rd, ...) ×1, even positions ×3.
  static int checkDigit(String first12) {
    int sum = 0;
    for (int i = 0; i < 12; i++) {
      final d = int.parse(first12[i]);
      sum += (i % 2 == 0) ? d : d * 3;
    }
    return (10 - (sum % 10)) % 10;
  }

  /// Generate one random in-store EAN-13: '2' + 11 random digits + checksum.
  static String generate() {
    final random = Random();
    final digits = List.generate(
        11, (_) => random.nextInt(10)); // 11 random digits after prefix
    final first12 = '2${digits.join()}';
    return '$first12${checkDigit(first12)}';
  }

  /// Generate a code that is not already in the saved list and not equal to
  /// any [existingBarcodes] (caller passes product barcodes from
  /// StorageService so the same code is never assigned twice).
  String generateUnique({Set<String>? existingBarcodes}) {
    for (int i = 0; i < 50; i++) {
      final code = generate();
      final isDuplicateInSaved = _barcodes.any((b) => b.code == code);
      final isDuplicateInProducts =
          existingBarcodes == null ? false : existingBarcodes.contains(code);
      if (!isDuplicateInSaved && !isDuplicateInProducts) return code;
    }
    // Practically unreachable (50 tries vs ~10^11 space) — but never crash.
    return generate();
  }

  // ---------------------------------------------------------------------------
  // CRUD
  // ---------------------------------------------------------------------------

  /// Add a saved barcode. Returns false if the code already exists.
  Future<bool> add(SavedBarcode barcode) async {
    if (_barcodes.any((b) => b.code == barcode.code)) return false;
    _barcodes.add(barcode);
    await _persist();
    return true;
  }

  /// Delete a saved barcode by id.
  Future<void> delete(String id) async {
    _barcodes.removeWhere((b) => b.id == id);
    await _persist();
  }

  /// Delete all saved barcodes (not exposed in UI yet; kept for settings).
  Future<void> clear() async {
    _barcodes = [];
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = jsonEncode(_barcodes.map((b) => b.toJson()).toList());
      await prefs.setString(_prefsKey, raw);
    } catch (e) {
      debugPrint('SavedBarcodeService persist failed: $e');
    }
  }
}
