import 'package:material_ui/material_ui.dart';

import '../../features/economy/screens/tasks_screen.dart';
import '../services/api_client.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Metadata for 3D-rendered PlayZone gifts.
class GiftItemMeta {
  const GiftItemMeta({
    required this.id,
    required this.category,
    required this.name,
    required this.cost,
    required this.charm,
    required this.assetPath,
    required this.lottiePath,
    this.badge,
  });

  final String id;
  final String category;
  final String name;
  final int cost;
  final int charm;
  final String assetPath;
  final String lottiePath;
  final String? badge;
}

const playZoneGiftCatalog = [
  GiftItemMeta(
    id: 'rose',
    category: 'Gift',
    name: 'Neon Rose',
    cost: 5,
    charm: 1,
    assetPath: 'assets/gifts/gift_rose.jpg',
    lottiePath: 'assets/animations/gift_rose.json',
    badge: 'Popular',
  ),
  GiftItemMeta(
    id: 'controller',
    category: 'Gift',
    name: 'Pro Controller',
    cost: 50,
    charm: 10,
    assetPath: 'assets/gifts/gift_controller.jpg',
    lottiePath: 'assets/animations/gift_controller.json',
  ),
  GiftItemMeta(
    id: 'crown',
    category: 'VIP',
    name: 'Royal Crown',
    cost: 100,
    charm: 20,
    assetPath: 'assets/gifts/gift_crown.jpg',
    lottiePath: 'assets/animations/gift_crown.json',
    badge: 'VIP',
  ),
  GiftItemMeta(
    id: 'supercar',
    category: 'Special',
    name: 'Cyber Car',
    cost: 500,
    charm: 100,
    assetPath: 'assets/gifts/gift_car.jpg',
    lottiePath: 'assets/animations/gift_car.json',
    badge: 'Luxury',
  ),
];

/// WePlay-style Gift Picker modal sheet with category tabs, 3D icons,
/// quantity selector (1x/10x/99x), 5:1 Charm preview, and Coin Return feedback.
Future<void> showGiftPickerSheet(
  BuildContext context, {
  required String receiverId,
  required String receiverName,
  String? roomId,
  ValueChanged<Map<String, dynamic>>? onGiftSent,
}) async {
  String selectedCategory = 'All';
  int selectedGiftIdx = 0;
  int quantity = 1;
  bool isSending = false;

  const categories = ['All', 'Gift', 'Special', 'VIP'];
  const quantities = [1, 10, 99];

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppTheme.radiusSheet),
      ),
    ),
    builder: (sheetCtx) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          final filtered = selectedCategory == 'All'
              ? playZoneGiftCatalog
              : playZoneGiftCatalog
                  .where((g) => g.category == selectedCategory)
                  .toList();
          if (selectedGiftIdx >= filtered.length) selectedGiftIdx = 0;
          final activeGift = filtered[selectedGiftIdx];
          final totalCost = activeGift.cost * quantity;
          final totalCharm = totalCost ~/ 5;
          final myCoins = ApiClient.currentUser?.coins ?? 2500;

          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Receiver + Category Tabs
                Row(
                  children: [
                    Text(
                      'To: $receiverName',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    ...categories.map((cat) {
                      final active = cat == selectedCategory;
                      return GestureDetector(
                        onTap: () => setSheetState(() {
                          selectedCategory = cat;
                          selectedGiftIdx = 0;
                        }),
                        child: Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: Text(
                            cat,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight:
                                  active ? FontWeight.w800 : FontWeight.w500,
                              color: active
                                  ? AppColors.textPrimary
                                  : AppColors.textMuted,
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  "Receiver's Charm +$totalCharm • Lucky Gold Return on every gift!",
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.warning,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),

                // 3D Gift Grid
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: filtered.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 0.78,
                  ),
                  itemBuilder: (_, index) {
                    final gift = filtered[index];
                    final isSelected = index == selectedGiftIdx;
                    return GestureDetector(
                      onTap: () => setSheetState(() => selectedGiftIdx = index),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary.withValues(alpha: 0.2)
                              : AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.border,
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.asset(
                                  gift.assetPath,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const Icon(
                                    Icons.card_giftcard_rounded,
                                    color: AppColors.warning,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              gift.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.monetization_on_rounded,
                                  size: 11,
                                  color: AppColors.warning,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  '${gift.cost}',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.warning,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),

                // Bottom Bar: Coins (+) | Quantity (1x/10x/99x) | Send Button
                Row(
                  children: [
                    GestureDetector(
                      onTap: () async {
                        Navigator.pop(sheetCtx);
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const TasksScreen(),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.monetization_on_rounded,
                              size: 16,
                              color: AppColors.warning,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$myCoins',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.add_circle_rounded,
                              size: 16,
                              color: AppColors.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    ...quantities.map((q) {
                      final active = q == quantity;
                      return GestureDetector(
                        onTap: () => setSheetState(() => quantity = q),
                        child: Container(
                          margin: const EdgeInsets.only(right: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.primary.withValues(alpha: 0.25)
                                : AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: active
                                  ? AppColors.primary
                                  : AppColors.border,
                            ),
                          ),
                          child: Text(
                            '${q}x',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: active
                                  ? AppColors.textPrimary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      );
                    }),
                    const SizedBox(width: 4),
                    ElevatedButton(
                      onPressed: isSending
                          ? null
                          : () async {
                              setSheetState(() => isSending = true);
                              if (ApiClient.currentUser == null) {
                                Navigator.pop(sheetCtx);
                                onGiftSent?.call({
                                  'giftId': activeGift.id,
                                  'giftName': activeGift.name,
                                  'quantity': quantity,
                                  'senderName': 'You',
                                  'charmGained': totalCharm,
                                  'coinsReturned': (totalCost * 0.4).round(),
                                  'isJackpot': false,
                                });
                                return;
                              }
                              try {
                                final res = await ApiClient.sendGift(
                                  receiverId: receiverId,
                                  giftId: activeGift.id,
                                  quantity: quantity,
                                  roomId: roomId,
                                );
                                if (!sheetCtx.mounted) return;
                                Navigator.pop(sheetCtx);
                                final coinsBack = res['coinsReturned'] ?? 0;
                                final jackpot = res['isJackpot'] == true;
                                onGiftSent?.call(
                                  res['gift'] as Map<String, dynamic>,
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      jackpot
                                          ? 'JACKPOT! +$coinsBack Gold Coins Returned!'
                                          : 'Sent ${quantity}x ${activeGift.name}! +$coinsBack Gold Returned!',
                                    ),
                                  ),
                                );
                              } catch (e) {
                                setSheetState(() => isSending = false);
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      e
                                          .toString()
                                          .replaceFirst('Exception: ', ''),
                                    ),
                                  ),
                                );
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.textPrimary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      child: Text(
                        isSending ? '...' : 'Send ($totalCost)',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
