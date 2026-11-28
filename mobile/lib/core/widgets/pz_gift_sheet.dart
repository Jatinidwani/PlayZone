import 'package:material_ui/material_ui.dart';

import '../../features/economy/screens/tasks_screen.dart';
import '../services/api_client.dart';
import 'pz_avatar.dart';

/// Represents a seated user (or single chat user) who can receive a gift.
class GiftRecipient {
  const GiftRecipient({
    required this.userId,
    required this.name,
    required this.initials,
    this.avatarUrl,
    this.seatLabel = '',
  });

  final String userId;
  final String name;
  final String initials;
  final String? avatarUrl;
  final String seatLabel;
}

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

/// WePlay-style Gift Wall modal sheet with seated-user PFP row,
/// category slider (Package/Gift/Special/Member/VIP), dynamic Charm info,
/// container-free grid with translucent selection highlight, coins, and qty+Send.
Future<void> showGiftPickerSheet(
  BuildContext context, {
  required String receiverId,
  required String receiverName,
  List<GiftRecipient>? seatedUsers,
  String? roomId,
  ValueChanged<Map<String, dynamic>>? onGiftSent,
}) async {
  String initialsOf(String name) {
    final c = name.trim();
    if (c.length >= 2) return c.substring(0, 2).toUpperCase();
    return c.isEmpty ? 'PZ' : c.toUpperCase();
  }

  final recipients = (seatedUsers != null && seatedUsers.isNotEmpty)
      ? seatedUsers
      : [
          GiftRecipient(
            userId: receiverId,
            name: receiverName,
            initials: initialsOf(receiverName),
          ),
        ];

  int selectedRecipientIdx = recipients.indexWhere((r) => r.userId == receiverId);
  if (selectedRecipientIdx < 0) selectedRecipientIdx = 0;

  String selectedCategory = 'Gift';
  int selectedGiftIdx = 0;
  int quantity = 1;
  bool isSending = false;

  const categories = ['Package', 'Gift', 'Special', 'Member', 'VIP'];
  const quantities = [1, 5, 10, 99];

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF171926),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (sheetCtx) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          final List<GiftItemMeta> filtered;
          if (selectedCategory == 'Gift') {
            filtered = playZoneGiftCatalog;
          } else if (selectedCategory == 'Special' ||
              selectedCategory == 'VIP') {
            filtered = playZoneGiftCatalog
                .where((g) => g.category == selectedCategory)
                .toList();
          } else {
            filtered = const [];
          }

          if (selectedGiftIdx >= filtered.length) selectedGiftIdx = 0;
          final activeGift = filtered.isNotEmpty ? filtered[selectedGiftIdx] : null;
          final activeRecipient = recipients[selectedRecipientIdx];

          final totalCost = (activeGift?.cost ?? 0) * quantity;
          final totalCharm = (activeGift?.charm ?? 0) * quantity;
          final maxGoldGain = totalCost * 3;
          final myCoins = ApiClient.currentUser?.coins ?? 2500;

          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Seated Users PFP Row
                  SizedBox(
                    height: 54,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: recipients.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (_, idx) {
                        final r = recipients[idx];
                        final isSelected = idx == selectedRecipientIdx;
                        return GestureDetector(
                          onTap: () =>
                              setSheetState(() => selectedRecipientIdx = idx),
                          child: SizedBox(
                            width: 46,
                            height: 52,
                            child: Stack(
                              alignment: Alignment.topCenter,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isSelected
                                          ? const Color(0xFFFB7185)
                                          : Colors.white24,
                                      width: isSelected ? 2 : 1,
                                    ),
                                  ),
                                  child: PZAvatar(
                                    initials: r.initials,
                                    avatarUrl: r.avatarUrl,
                                    size: 38,
                                  ),
                                ),
                                if (r.seatLabel.isNotEmpty)
                                  Positioned(
                                    bottom: 0,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? const Color(0xFFFB7185)
                                            : const Color(0xFF0F172A),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: Colors.white24,
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Text(
                                        r.seatLabel,
                                        style: const TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 2. Category Tabs Slider: Package | Gift | Special | Member | VIP
                  SizedBox(
                    height: 32,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: categories.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 22),
                      itemBuilder: (_, i) {
                        final cat = categories[i];
                        final active = cat == selectedCategory;
                        return GestureDetector(
                          onTap: () => setSheetState(() {
                            selectedCategory = cat;
                            selectedGiftIdx = 0;
                          }),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                cat,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: active ? Colors.white : Colors.white54,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Container(
                                width: 22,
                                height: 2.5,
                                decoration: BoxDecoration(
                                  color: active
                                      ? Colors.white
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),

                  // 3. Dynamic Charm + Gain Info Line
                  if (activeGift != null)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Charm +$totalCharm, Gain up to $maxGoldGain Gold Coins',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Colors.white60,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Sending gifts increases receiver Charm and can return bonus Gold Coins!',
                                ),
                              ),
                            );
                          },
                          child: const Icon(
                            Icons.help_outline_rounded,
                            size: 16,
                            color: Colors.white54,
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 10),

                  // 4. Gift Grid (no container boxes; translucent highlight only on selected)
                  if (filtered.isEmpty)
                    SizedBox(
                      height: 160,
                      child: Center(
                        child: Text(
                          'No $selectedCategory items yet',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filtered.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 4,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                        childAspectRatio: 0.76,
                      ),
                      itemBuilder: (_, index) {
                        final gift = filtered[index];
                        final isSelected = index == selectedGiftIdx;
                        return GestureDetector(
                          onTap: () =>
                              setSheetState(() => selectedGiftIdx = index),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? Colors.white.withValues(alpha: 0.09)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: isSelected
                                  ? Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.22,
                                      ),
                                    )
                                  : null,
                            ),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      child: Center(
                                        child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          child: Image.asset(
                                            gift.assetPath,
                                            fit: BoxFit.contain,
                                            errorBuilder: (_, _, _) =>
                                                const Icon(
                                              Icons.card_giftcard_rounded,
                                              color: Color(0xFFFBBF24),
                                              size: 30,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      gift.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Icon(
                                          Icons.monetization_on_rounded,
                                          size: 11,
                                          color: Color(0xFFFBBF24),
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          '${gift.cost}',
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white70,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                if (gift.badge != null)
                                  Positioned(
                                    top: -2,
                                    right: 0,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: gift.badge == 'VIP'
                                            ? const Color(0xFF9333EA)
                                            : gift.badge == 'Luxury'
                                                ? const Color(0xFFF97316)
                                                : const Color(0xFFEC4899),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        gift.badge!,
                                        style: const TextStyle(
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 14),

                  // 5. Bottom Bar: Coins (left) | Qty Dropdown + Send Pill (right)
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
                        child: Row(
                          children: [
                            const Icon(
                              Icons.monetization_on_rounded,
                              size: 18,
                              color: Color(0xFFFBBF24),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '$myCoins',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.add_rounded,
                              size: 16,
                              color: Color(0xFFFBBF24),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Container(
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PopupMenuButton<int>(
                              color: const Color(0xFF23263A),
                              initialValue: quantity,
                              onSelected: (q) =>
                                  setSheetState(() => quantity = q),
                              itemBuilder: (_) => quantities
                                  .map(
                                    (q) => PopupMenuItem<int>(
                                      value: q,
                                      child: Text(
                                        '$q',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      '$quantity',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    const Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      color: Colors.white70,
                                      size: 16,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: (isSending || activeGift == null)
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
                                          'coinsReturned':
                                              (totalCost * 0.4).round(),
                                          'isJackpot': false,
                                        });
                                        return;
                                      }
                                      try {
                                        final res = await ApiClient.sendGift(
                                          receiverId: activeRecipient.userId,
                                          giftId: activeGift.id,
                                          quantity: quantity,
                                          roomId: roomId,
                                        );
                                        if (!sheetCtx.mounted) return;
                                        Navigator.pop(sheetCtx);
                                        final coinsBack =
                                            res['coinsReturned'] ?? 0;
                                        final jackpot = res['isJackpot'] == true;
                                        onGiftSent?.call(
                                          res['gift'] as Map<String, dynamic>,
                                        );
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              jackpot
                                                  ? 'JACKPOT! +$coinsBack Gold Coins Returned!'
                                                  : 'Sent ${quantity}x ${activeGift.name} to ${activeRecipient.name}! +$coinsBack Gold Returned!',
                                            ),
                                          ),
                                        );
                                      } catch (e) {
                                        setSheetState(() => isSending = false);
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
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
                              child: Container(
                                height: 36,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                decoration: BoxDecoration(
                                  color: activeGift == null
                                      ? Colors.white24
                                      : const Color(0xFFFB7185),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  isSending ? '...' : 'Send',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
