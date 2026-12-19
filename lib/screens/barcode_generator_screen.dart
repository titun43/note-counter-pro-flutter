// =============================================================================
// Note Counter Pro - Barcode Generator Screen
// =============================================================================
// Generate Code128 / EAN-13 / Code39 barcodes, share as PNG — and now:
//   - SAVE: keeps generated barcodes in a local list (SharedPreferences
//     via SavedBarcodeService) so the user can re-open them later.
//   - PRINT: prints a scannable price-tag style label of a saved barcode
//     to the connected thermal printer (via the shared PriceTagSheet).
//   - Random in-store EAN-13 generator (prefix '2' + checksum) button.
//
// Saved list also auto-receives codes generated from the Add Product
// form's dice button.
// =============================================================================

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:barcode_widget/barcode_widget.dart';
import 'package:share_plus/share_plus.dart';
import 'package:screenshot/screenshot.dart';
import 'package:path_provider/path_provider.dart';
import '../services/feedback_service.dart';
import '../services/saved_barcode_service.dart';
import '../models/saved_barcode.dart';
import '../utils/constants.dart';
import '../utils/app_localizations.dart';
import '../widgets/banner_ad_widget.dart';
import '../widgets/price_tag_sheet.dart';

class BarcodeGeneratorScreen extends StatefulWidget {
  const BarcodeGeneratorScreen({super.key});

  @override
  State<BarcodeGeneratorScreen> createState() => _BarcodeGeneratorScreenState();
}

class _BarcodeGeneratorScreenState extends State<BarcodeGeneratorScreen> {
  final _contentController = TextEditingController();
  final _screenshotController = ScreenshotController();
  int _barcodeType = 0;
  String? _barcodeData;
  final _barcodeTypes = [
    {'name': 'Code128', 'type': Barcode.code128()},
    {'name': 'EAN-13', 'type': Barcode.ean13()},
    {'name': 'Code39', 'type': Barcode.code39()},
  ];

  List<SavedBarcode> _saved = [];

  @override
  void initState() {
    super.initState();
    _refreshSaved();
  }

  void _refreshSaved() {
    setState(() => _saved = SavedBarcodeService().all.reversed.toList());
  }

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  void _generate() {
    final content = _contentController.text.trim();
    if (content.isEmpty) return;
    if (_barcodeType == 1 &&
        (content.length < 12 || content.length > 13 || int.tryParse(content) == null)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(context.loc.t('barcodeEan13Error')),
          backgroundColor: AppColors.danger));
      return;
    }
    setState(() => _barcodeData = content);
  }

  /// Generate a random in-store EAN-13, fill the field and show it.
  void _generateRandomEan13() {
    final code = SavedBarcodeService().generateUnique();
    setState(() {
      _barcodeType = 1; // EAN-13 chip
      _contentController.text = code;
      _barcodeData = code;
    });
    FeedbackService().click();
  }

  /// Save the current barcode to the saved list.
  Future<void> _saveCurrent() async {
    if (_barcodeData == null) return;
    final ok = await SavedBarcodeService().add(
      SavedBarcode.create(code: _barcodeData!),
    );
    if (!mounted) return;
    FeedbackService().success();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(context.loc.t(ok ? 'barcodeSaved' : 'barcodeDuplicate')),
      backgroundColor: ok ? AppColors.success : AppColors.warning,
      duration: const Duration(seconds: 1),
    ));
    _refreshSaved();
  }

  /// Print a saved barcode as a price-tag style label.
  Future<void> _printSaved(SavedBarcode b) async {
    await showPriceTagSheet(
      context,
      productName: b.productName ?? b.code,
      price: 0,
      barcode: b.code,
    );
  }

  Future<void> _shareBarcode() async {
    if (_barcodeData == null) return;
    try {
      final image = await _screenshotController.capture();
      if (image == null) return;
      final tempDir = await getTemporaryDirectory();
      final file = File(
          '${tempDir.path}/barcode_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(image);
      await Share.shareXFiles([XFile(file.path)], subject: 'Barcode');
    } catch (e) {
      debugPrint('Share barcode failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final loc = context.loc;
    return Scaffold(
      backgroundColor: isDark ? AppColors.bgDark : AppColors.bgLight,
      body: SafeArea(
        child: Column(children: [
          const BannerAdWidget(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey[900] : Colors.grey[50],
              border: Border(
                bottom: BorderSide(
                  color: isDark ? Colors.grey[800]! : Colors.grey[200]!,
                  width: 0.5,
                ),
              ),
            ),
            child: Row(children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, size: 22),
                onPressed: () => Navigator.pop(context),
              ),
              Text(loc.t('barcodeGenerator'),
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ]),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Type chips
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _barcodeTypes.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final type = _barcodeTypes[index];
                        final isSelected = _barcodeType == index;
                        return ChoiceChip(
                          label: Text(type['name'] as String),
                          selected: isSelected,
                          onSelected: (_) {
                            setState(() {
                              _barcodeType = index;
                              _barcodeData = null;
                              _contentController.clear();
                            });
                          },
                          selectedColor: AppColors.primary,
                          labelStyle: TextStyle(
                            color: isSelected ? AppColors.bgDark : null,
                            fontWeight: FontWeight.bold,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Content + random EAN-13 dice
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _contentController,
                        decoration: InputDecoration(
                          labelText: loc.t('barcodeContent'),
                          border: const OutlineInputBorder(),
                          prefixIcon: const Icon(Icons.qr_code_2),
                        ),
                        keyboardType: _barcodeType == 1
                            ? TextInputType.number
                            : TextInputType.text,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF6366F1), Color(0xFF4F46E5)],
                        ),
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF6366F1).withOpacity(0.3),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: IconButton(
                        icon: const Icon(Icons.casino, color: Colors.white, size: 22),
                        onPressed: _generateRandomEan13,
                        tooltip: loc.t('randomEan13'),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 16),

                  // Generate
                  FilledButton.icon(
                    onPressed: () {
                      FeedbackService().click();
                      _generate();
                    },
                    icon: const Icon(Icons.qr_code),
                    label: Text(loc.t('qrGenerate'),
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.bgDark,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Preview
                  if (_barcodeData != null) ...[
                    Screenshot(
                      controller: _screenshotController,
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: const Color(0xFFD4AF37).withOpacity(0.3)),
                        ),
                        child: Column(children: [
                          BarcodeWidget(
                            barcode: _barcodeTypes[_barcodeType]['type'] as Barcode,
                            data: _barcodeData!,
                            width: double.infinity,
                            height: 120,
                            color: Colors.black,
                            errorBuilder: (context, error) => Text(error.toString(),
                                style: const TextStyle(
                                    color: Colors.red, fontSize: 12)),
                          ),
                          const SizedBox(height: 8),
                          Text(_barcodeData!,
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black)),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Save + Share row
                    Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            FeedbackService().tap();
                            _saveCurrent();
                          },
                          icon: const Icon(Icons.bookmark_add_outlined),
                          label: Text(loc.t('save')),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.success,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            FeedbackService().tap();
                            _shareBarcode();
                          },
                          icon: const Icon(Icons.share),
                          label: Text(loc.t('qrShare')),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.info,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 24),
                  ],

                  // Saved barcodes list
                  if (_saved.isNotEmpty) ...[
                    Row(children: [
                      const Icon(Icons.bookmarks_outlined,
                          size: 18, color: AppColors.primary),
                      const SizedBox(width: 6),
                      Text(loc.t('savedBarcodes'),
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      const Spacer(),
                      Text('${_saved.length}',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: Colors.grey)),
                    ]),
                    const SizedBox(height: 8),
                    ..._saved.map((b) => _savedTile(b, isDark)),
                  ],
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _savedTile(SavedBarcode b, bool isDark) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? AppColors.bgCardDark : AppColors.bgCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: isDark ? Colors.grey[700]! : Colors.grey[300]!),
      ),
      child: Row(children: [
        const Icon(Icons.barcode_reader, size: 22, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(b.code,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
              if (b.productName != null && b.productName!.isNotEmpty)
                Text(b.productName!,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: Colors.grey),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        // Print
        IconButton(
          icon: const Icon(Icons.print_outlined, size: 20),
          tooltip: context.loc.t('printLabel'),
          onPressed: () {
            FeedbackService().tap();
            _printSaved(b);
          },
        ),
        // Delete
        IconButton(
          icon: Icon(Icons.delete_outline,
              size: 20, color: AppColors.danger),
          tooltip: context.loc.t('confirmDelete'),
          onPressed: () async {
            await SavedBarcodeService().delete(b.id);
            _refreshSaved();
          },
        ),
      ]),
    );
  }
}
