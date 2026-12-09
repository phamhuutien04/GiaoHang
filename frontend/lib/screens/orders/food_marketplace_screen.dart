import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import 'order_create_screen.dart';

class FoodMarketplaceScreen extends StatefulWidget {
  const FoodMarketplaceScreen({super.key});

  @override
  State<FoodMarketplaceScreen> createState() => _FoodMarketplaceScreenState();
}

class _FoodMarketplaceScreenState extends State<FoodMarketplaceScreen> {
  final _auth = AuthService();
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  String? _error;
  String _selectedCategory = '';
  List<Map<String, dynamic>> _products = const [];

  // Cart is scoped to 1 shop at a time so pickup address is unambiguous
  int? _cartBusinessId;
  final Map<int, int> _cartQty = {};

  static const _categories = [
    ('', 'Tất cả'),
    ('food', 'Đồ ăn'),
    ('drink', 'Nước uống'),
    ('combo', 'Combo'),
  ];

  static const _categoryNames = {
    'food': 'Đồ ăn',
    'drink': 'Nước uống',
    'combo': 'Combo',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await _auth.marketplaceProducts(
        category: _selectedCategory.isEmpty ? null : _selectedCategory,
      );
      if (!mounted) return;
      setState(() {
        _products = raw
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loading = false;
      });
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể tải danh sách gian hàng đồ ăn.';
        _loading = false;
      });
    }
  }

  String _fmtVnd(num amount) {
    final s = amount.round().toString();
    return '${s.replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')} đ';
  }

  String? _resolveImageUrl(dynamic raw) {
    final p = raw?.toString().trim() ?? '';
    if (p.isEmpty) return null;
    if (p.startsWith('http://') || p.startsWith('https://')) return p;
    final clean = p.startsWith('/') ? p : '/$p';
    return '${AuthService.apiBaseUrl}$clean';
  }

  String _fold(String input) {
    const map = {
      'à': 'a', 'á': 'a', 'ạ': 'a', 'ả': 'a', 'ã': 'a',
      'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ậ': 'a', 'ẩ': 'a', 'ẫ': 'a',
      'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ặ': 'a', 'ẳ': 'a', 'ẵ': 'a',
      'è': 'e', 'é': 'e', 'ẹ': 'e', 'ẻ': 'e', 'ẽ': 'e',
      'ê': 'e', 'ề': 'e', 'ế': 'e', 'ệ': 'e', 'ể': 'e', 'ễ': 'e',
      'ì': 'i', 'í': 'i', 'ị': 'i', 'ỉ': 'i', 'ĩ': 'i',
      'ò': 'o', 'ó': 'o', 'ọ': 'o', 'ỏ': 'o', 'õ': 'o',
      'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ộ': 'o', 'ổ': 'o', 'ỗ': 'o',
      'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ợ': 'o', 'ở': 'o', 'ỡ': 'o',
      'ù': 'u', 'ú': 'u', 'ụ': 'u', 'ủ': 'u', 'ũ': 'u',
      'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ự': 'u', 'ử': 'u', 'ữ': 'u',
      'ỳ': 'y', 'ý': 'y', 'ỵ': 'y', 'ỷ': 'y', 'ỹ': 'y',
      'đ': 'd',
    };
    final lower = input.toLowerCase();
    final sb = StringBuffer();
    for (var i = 0; i < lower.length; i++) {
      sb.write(map[lower[i]] ?? lower[i]);
    }
    return sb.toString();
  }

  void _updateCart(Map<String, dynamic> product, int delta) {
    final prodId = (product['id'] as num).toInt();
    final bizId = (product['businessId'] as num).toInt();
    setState(() {
      if (_cartBusinessId != null && _cartBusinessId != bizId && delta > 0) {
        _cartQty.clear();
        _cartBusinessId = bizId;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Đã chuyển giỏ hàng sang quán ${product['businessName'] ?? ''}.',
            ),
          ),
        );
      }
      _cartBusinessId ??= bizId;
      final next = (_cartQty[prodId] ?? 0) + delta;
      if (next <= 0) {
        _cartQty.remove(prodId);
        if (_cartQty.isEmpty) _cartBusinessId = null;
      } else {
        _cartQty[prodId] = next;
      }
    });
  }

  void _checkout() {
    if (_cartQty.isEmpty || _cartBusinessId == null) return;
    final selectedItems = _products
        .where((p) => _cartQty.containsKey((p['id'] as num).toInt()))
        .toList();
    if (selectedItems.isEmpty) return;

    final first = selectedItems.first;
    final shopName = (first['businessName'] ?? 'Quán ăn').toString().trim();
    final shopPhone = (first['businessPhone'] ?? '').toString().trim();
    final shopAddress = (first['businessAddress'] ?? '').toString().trim();
    final shopLat = (first['businessLatitude'] as num?)?.toDouble();
    final shopLng = (first['businessLongitude'] as num?)?.toDouble();

    var subtotal = 0.0;
    final itemLines = <String>[];
    for (final item in selectedItems) {
      final id = (item['id'] as num).toInt();
      final qty = _cartQty[id] ?? 0;
      if (qty <= 0) continue;
      final price = (item['price'] as num?)?.toDouble() ?? 0;
      subtotal += price * qty;
      itemLines.add('${qty}x ${item['name']}');
    }
    final description =
        '[Đặt đồ ăn · $shopName] ${itemLines.join(', ')} (Tiền món: ${_fmtVnd(subtotal)})';

    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => CreateOrderScreen(
          initialCategory: 'food',
          businessId: _cartBusinessId,
          initialFoodSubtotal: subtotal,
          initialPickupName: shopName,
          initialPickupPhone: shopPhone,
          initialPickupAddress: shopAddress,
          initialPickupLatitude: shopLat,
          initialPickupLongitude: shopLng,
          initialDescription: description,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _fold(_searchCtrl.text.trim());
    final filtered = query.isEmpty
        ? _products
        : _products.where((p) {
            final name = _fold(p['name']?.toString() ?? '');
            final shop = _fold(p['businessName']?.toString() ?? '');
            final desc = _fold(p['description']?.toString() ?? '');
            return name.contains(query) ||
                shop.contains(query) ||
                desc.contains(query);
          }).toList();

    // Group products by businessId
    final shopMap = <int, List<Map<String, dynamic>>>{};
    for (final p in filtered) {
      final bid = (p['businessId'] as num).toInt();
      shopMap.putIfAbsent(bid, () => []).add(p);
    }
    final shopEntries = shopMap.entries.toList();

    // Compute cart summary
    var totalItems = 0;
    var subtotal = 0.0;
    String? cartShopName;
    for (final p in _products) {
      final id = (p['id'] as num).toInt();
      final qty = _cartQty[id] ?? 0;
      if (qty > 0) {
        totalItems += qty;
        subtotal += ((p['price'] as num?)?.toDouble() ?? 0) * qty;
        cartShopName ??= p['businessName']?.toString();
      }
    }

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: AppGradients.background),
        child: SafeArea(
          child: Column(
            children: [
              // ── Top Bar ──
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: AppDeco.card(radius: 12),
                        child: Icon(Icons.arrow_back_ios_new_rounded,
                            color: AppColors.textSecondary, size: 17),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Gian hàng Đồ ăn & Nước uống',
                            style: GoogleFonts.inter(
                              color: AppColors.textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Chọn món từ các quán đối tác & giao tận nơi',
                            style: GoogleFonts.inter(
                              color: AppColors.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tải lại',
                      onPressed: _loading ? null : _load,
                      icon: const Icon(Icons.refresh_rounded,
                          color: AppColors.accent),
                    ),
                  ],
                ),
              ),

              // ── Search & Category Filter ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      style: GoogleFonts.inter(
                          color: AppColors.textPrimary, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Tìm món ăn, nước uống hoặc tên quán...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        isDense: true,
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded, size: 18),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() {});
                                },
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _categories.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final (code, label) = _categories[i];
                          final selected = _selectedCategory == code;
                          return ChoiceChip(
                            label: Text(label),
                            selected: selected,
                            onSelected: (_) {
                              setState(() => _selectedCategory = code);
                              _load();
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // ── Shop List ──
              Expanded(
                child: _loading
                    ? const Center(
                        child:
                            CircularProgressIndicator(color: AppColors.accent),
                      )
                    : _error != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(_error!,
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.inter(
                                          color: AppColors.error)),
                                  const SizedBox(height: 12),
                                  FilledButton(
                                    onPressed: _load,
                                    child: const Text('Thử lại'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : shopEntries.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(28),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.restaurant_menu_rounded,
                                          size: 52, color: AppColors.textMuted),
                                      const SizedBox(height: 12),
                                      Text(
                                        (_selectedCategory.isNotEmpty ||
                                                query.isNotEmpty)
                                            ? 'Chưa có món nào phù hợp'
                                            : 'Chưa có quán nào mở bán lúc này',
                                        style: GoogleFonts.inter(
                                          color: AppColors.textPrimary,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        (_selectedCategory.isNotEmpty ||
                                                query.isNotEmpty)
                                            ? 'Hãy thử chuyển sang mục khác hoặc xem tất cả các món đang bán.'
                                            : 'Các quán đối tác đang cập nhật thực đơn, vui lòng quay lại sau.',
                                        textAlign: TextAlign.center,
                                        style: GoogleFonts.inter(
                                          color: AppColors.textSecondary,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      if (_selectedCategory.isNotEmpty ||
                                          query.isNotEmpty)
                                        FilledButton.icon(
                                          onPressed: () {
                                            _searchCtrl.clear();
                                            setState(
                                                () => _selectedCategory = '');
                                            _load();
                                          },
                                          icon: const Icon(
                                              Icons.grid_view_rounded,
                                              size: 18),
                                          label: const Text('Xem tất cả món'),
                                        )
                                      else
                                        OutlinedButton.icon(
                                          onPressed: _load,
                                          icon: const Icon(
                                              Icons.refresh_rounded,
                                              size: 18),
                                          label: const Text('Tải lại thực đơn'),
                                        ),
                                    ],
                                  ),
                                ),
                              )
                            : RefreshIndicator(
                                onRefresh: _load,
                                child: ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(
                                      16, 4, 16, 100),
                                  itemCount: shopEntries.length,
                                  itemBuilder: (_, idx) {
                                    final items = shopEntries[idx].value;
                                    final first = items.first;
                                    final shopName =
                                        (first['businessName'] ?? 'Quán ăn')
                                            .toString();
                                    final shopAddress =
                                        (first['businessAddress'] ?? '')
                                            .toString()
                                            .trim();
                                    final shopPhone =
                                        (first['businessPhone'] ?? '')
                                            .toString()
                                            .trim();
                                    return _buildShopCard(
                                      shopName: shopName,
                                      shopAddress: shopAddress,
                                      shopPhone: shopPhone,
                                      items: items,
                                    );
                                  },
                                ),
                              ),
              ),

              // ── Bottom Cart Bar ──
              if (totalItems > 0)
                Material(
                  color: AppColors.surfaceCard,
                  elevation: 10,
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: AppDeco.iconBox(
                              AppColors.gold.withValues(alpha: .16),
                              radius: 12,
                            ),
                            child: const Icon(Icons.shopping_bag_rounded,
                                color: AppColors.gold, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${cartShopName ?? 'Giỏ hàng'} · $totalItems món',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  _fmtVnd(subtotal),
                                  style: GoogleFonts.inter(
                                    color: AppColors.accent,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          FilledButton.icon(
                            onPressed: _checkout,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.accent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 12),
                            ),
                            icon: const Icon(Icons.delivery_dining_rounded,
                                size: 18),
                            label: const Text(
                              'Đặt giao ngay',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShopCard({
    required String shopName,
    required String shopAddress,
    required String shopPhone,
    required List<Map<String, dynamic>> items,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: AppDeco.card(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Shop header
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: AppDeco.iconBox(
                  AppColors.gold.withValues(alpha: .16),
                  radius: 12,
                ),
                child: const Icon(Icons.storefront_rounded,
                    color: AppColors.gold, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shopName,
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (shopAddress.isNotEmpty)
                      Text(
                        shopAddress,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    if (shopPhone.isNotEmpty)
                      Text(
                        'SĐT quán: $shopPhone',
                        style: GoogleFonts.inter(
                          color: AppColors.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ),
              ),
              StatusBadge(
                label: '${items.length} món',
                color: AppColors.accent,
                small: true,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(
              height: 1, color: AppColors.textMuted.withValues(alpha: .18)),
          const SizedBox(height: 12),

          // Dishes
          ...items.map((item) {
            final id = (item['id'] as num).toInt();
            final qty = _cartQty[id] ?? 0;
            final cat = item['category']?.toString() ?? 'food';
            final catLabel = _categoryNames[cat] ?? 'Đồ ăn';
            final price = (item['price'] as num?) ?? 0;
            final desc = item['description']?.toString().trim() ?? '';
            final imgUrl = _resolveImageUrl(item['imageUrl']);

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: qty > 0
                      ? AppColors.accent.withValues(alpha: .5)
                      : AppColors.textMuted.withValues(alpha: .16),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    clipBehavior: Clip.antiAlias,
                    decoration: AppDeco.iconBox(
                      AppColors.gold.withValues(alpha: .14),
                      radius: 12,
                    ),
                    child: imgUrl != null
                        ? Image.network(
                            imgUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(
                              cat == 'drink'
                                  ? Icons.local_cafe_rounded
                                  : Icons.fastfood_rounded,
                              color: AppColors.gold,
                              size: 26,
                            ),
                          )
                        : Icon(
                            cat == 'drink'
                                ? Icons.local_cafe_rounded
                                : Icons.fastfood_rounded,
                            color: AppColors.gold,
                            size: 26,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['name']?.toString() ?? '',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            color: AppColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          catLabel,
                          style: GoogleFonts.inter(
                            color: AppColors.textMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (desc.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            desc,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              color: AppColors.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Text(
                          _fmtVnd(price),
                          style: GoogleFonts.inter(
                            color: AppColors.accent,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (qty == 0)
                    FilledButton(
                      onPressed: () => _updateCart(item, 1),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(
                        '+ Chọn',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w800),
                      ),
                    )
                  else
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _updateCart(item, -1),
                          icon: const Icon(Icons.remove_circle_outline_rounded,
                              color: AppColors.error, size: 22),
                        ),
                        Text(
                          '$qty',
                          style: GoogleFonts.inter(
                            color: AppColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _updateCart(item, 1),
                          icon: const Icon(Icons.add_circle_rounded,
                              color: AppColors.accent, size: 22),
                        ),
                      ],
                    ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
