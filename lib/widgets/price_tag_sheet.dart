// =============================================================================
// Note Counter Pro - Price Tag Print Sheet (shared)
// =============================================================================
// Bottom sheet shown after a product is saved (or from the Inventory row
// print icon, or from the Barcode Generator's saved list). Lets the user
// pick how many label copies to print and prints a scannable price tag
// (name + price + native EAN-13 barcode) to the connected thermal printer.
//
// If no printer is connected, offers a direct hop to the Printer connect
// screen; the tag details are re-printable from Inventory afterwards.
//
// NOTE: Price Tag printing is FREE for all users (not premium-gated).
// =============================================================================

import 'package:flutter/material.dart';
import '../services/printer_service.dart';
import '../services/feedback_service.dart';
import '../utils/constants.dart';
import '../utils/app_localizations.dart';
import '../screens/printer_screen.dart';

/// Show the price-tag print sheet for a product.
///
/// [productName] / [price] / [barcode] come from the saved Product.
/// [currencySymbol] defaults to '₹' (Indian shop context).
/// [price] may be 0 for a standalone saved barcode (no product price)
/// — the price line is then omitted on the printed tag.
Future<void> showPriceTagSheet(
  BuildContext context, {
  required String productName,
  required double price,
  required String? barcode,
  String currencySymbol = '₹',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _PriceTagSheet(
      productName: productName,
      price: price,
      barcode: barcode,
      currencySymbol: currencySymbol,
    ),
  );
}

class _PriceTagSheet extends StatefulWidget {
  final String productName;
  final double price;
  final String? barcode;
  final String currencySymbol;

  const _PriceTagSheet({
    required this.productName,
    required this.price,
    required this.barcode,
    required this.currencySymbol,
  });

  @override
  State<_PriceTagSheet> createState() => _PriceTagSheetState();
}

class _PriceTagSheetState extends State<_PriceTagSheet> {
  int _copies = 1;
  bool _isPrinting = false;

  @override
  Widget build(BuildContext context) {
    final loc = context.loc;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isConnected = PrinterService().isConnected;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.bgCardDark : AppColors.bgCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Handle
            Center(
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[600] : Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Title + product info
            Row(
              children: [
                const Icon(Icons.sell_outlined, color: AppColors.primary, size: 24),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    loc.t('printPriceTag'),
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${widget.productName} • ${widget.currencySymbol}${widget.price.toStringAsFixed(2)}'
              '${widget.barcode != null && widget.barcode!.isNotEmpty ? ' • ${widget.barcode}' : ''}',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: isDark ? Colors.white60 : Colors.black54),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 16),

            // Printer status
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: (isConnected ? AppColors.success : AppColors.danger)
                    .withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(
                    isConnected ? Icons.check_circle : Icons.print_disabled,
                    size: 18,
                    color: isConnected ? AppColors.success : AppColors.danger,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isConnected
                          ? loc.t('printerConnected')
                          : loc.t('printerNotConnected'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Copies stepper
            if (isConnected) ...[
              Text(
                loc.t('howManyLabels'),
                style: theme.textTheme.bodySmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _stepBtn(Icons.remove, () => setState(() {
                    if (_copies > 1) _copies--;
                  }), isDark),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 18),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.primary, width: 1.5),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$_copies',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  _stepBtn(Icons.add, () => setState(() {
                    if (_copies < 50) _copies++;
                  }), isDark),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      loc.t('labelsUnit'),
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: isDark ? Colors.white60 : Colors.black54),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Print button
              FilledButton.icon(
                onPressed: _isPrinting ? null : _print,
                icon: _isPrinting
                    ? const SizedBox(
                        width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.print),
                label: Text(loc.t('printTagBtn')),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.bgDark,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(loc.t('printLater')),
              ),
            ] else ...[
              // Not connected — offer to go connect
              FilledButton.icon(
                onPressed: () {
                  FeedbackService().tap();
                  // Capture the navigator BEFORE popping the sheet.
                  final nav = Navigator.of(context);
                  Navigator.pop(context); // close sheet first
                  nav.push(
                    MaterialPageRoute(builder: (_) => const PrinterScreen()),
                  );
                },
                icon: const Icon(Icons.link),
                label: Text(loc.t('connectPrinter')),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(loc.t('printLater')),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _stepBtn(IconData icon, VoidCallback onTap, bool isDark) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () { FeedbackService().tap(); onTap(); },
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark ? Colors.grey[800] : Colors.grey[200],
        ),
        child: Icon(icon, size: 20),
      ),
    );
  }

  Future<void> _print() async {
    setState(() => _isPrinting = true);
    FeedbackService().click();

    final success = await PrinterService().printPriceTag(
      productName: widget.productName,
      price: widget.price,
      barcode: widget.barcode,
      currencySymbol: widget.currencySymbol,
      copies: _copies,
    );

    if (!mounted) return;
    setState(() => _isPrinting = false);
    // Capture everything BEFORE popping the sheet — the sheet's context
    // is deactivated after pop, so using it afterwards can crash.
    final messenger = ScaffoldMessenger.of(context);
    final printedMsg = context.loc.t('priceTagPrinted');
    final failedMsg = context.loc.t('printFailed');
    Navigator.pop(context);

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          success ? '✅ $printedMsg ($_copies)' : failedMsg,
        ),
        backgroundColor: success ? AppColors.success : AppColors.danger,
      ),
    );
  }
}
