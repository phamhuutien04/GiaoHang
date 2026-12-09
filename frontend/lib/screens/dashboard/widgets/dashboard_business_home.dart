part of '../dashboard_screen.dart';

class _BusinessHome extends StatefulWidget {
  const _BusinessHome({
    required this.name,
    required this.onOpenOrders,
    required this.onOpenProfile,
  });

  final String name;
  final VoidCallback onOpenOrders;
  final VoidCallback onOpenProfile;

  @override
  State<_BusinessHome> createState() => _BusinessHomeState();
}

class _BusinessHomeState extends State<_BusinessHome> {
  final _auth = AuthService();
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _business;
  List<Map<String, dynamic>> _products = const [];
  List<Map<String, dynamic>> _orders = const [];
  double _shopCommissionPercent = 15;
  Map<String, dynamic> _orderSummary = const {};
  int _activeTab = 0; // 0 = Thực đơn, 1 = Đơn đặt món
  int _visibleOrdersCount = 5;

  static const _categoryLabels = <String, String>{
    'food': 'Đồ ăn',
    'drink': 'Nước uống',
    'combo': 'Combo Đồ ăn & Nước uống',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _auth.myBusinesses();
      if (!mounted) return;
      if (list.isEmpty) {
        setState(() {
          _business = null;
          _products = const [];
          _orderSummary = const {};
          _loading = false;
        });
        return;
      }
      final biz = Map<String, dynamic>.from(list.first as Map);
      final bizId = (biz['id'] as num).toInt();
      final results = await Future.wait([
        _auth.businessProductsDetail(bizId),
        _auth.businessOrders(bizId).catchError((_) => <String, dynamic>{}),
      ]);
      if (!mounted) return;
      final productsRes = results[0];
      final productsRaw = (productsRes['products'] as List<dynamic>?) ?? const [];
      final ordersRaw = results[1];
      final ordersList = (ordersRaw['orders'] as List<dynamic>?) ?? const [];
      setState(() {
        _business = biz;
        _shopCommissionPercent =
            (productsRes['shopCommissionPercent'] as num?)?.toDouble() ?? 15;
        _products = productsRaw
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _orders = ordersList
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _orderSummary =
            (ordersRaw['summary'] as Map<String, dynamic>?) ?? const {};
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
        _error = 'Không thể tải dữ liệu cửa hàng.';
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

  Future<void> _openCreateOrEditShopDialog({Map<String, dynamic>? existing}) async {
    final nameCtrl =
        TextEditingController(text: existing?['businessName']?.toString() ?? '');
    final phoneCtrl =
        TextEditingController(text: existing?['phone']?.toString() ?? '');
    final taxCtrl =
        TextEditingController(text: existing?['taxCode']?.toString() ?? '');
    final formKey = GlobalKey<FormState>();
    var saving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(
            existing == null ? 'Mở cửa hàng (Business)' : 'Cập nhật cửa hàng',
            style: GoogleFonts.inter(fontWeight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Tên cửa hàng / Doanh nghiệp *',
                      prefixIcon: Icon(Icons.storefront_outlined),
                    ),
                    validator: (v) => (v?.trim().isEmpty ?? true)
                        ? 'Vui lòng nhập tên cửa hàng.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Số điện thoại liên hệ *',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                    validator: (v) => (v?.trim().length ?? 0) < 8
                        ? 'Số điện thoại không hợp lệ.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: taxCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Mã số thuế (không bắt buộc)',
                      prefixIcon: Icon(Icons.receipt_long_outlined),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogCtx, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() => saving = true);
                      try {
                        final payload = {
                          'businessName': nameCtrl.text.trim(),
                          'phone': phoneCtrl.text.trim(),
                          if (taxCtrl.text.trim().isNotEmpty)
                            'taxCode': taxCtrl.text.trim(),
                        };
                        if (existing == null) {
                          await _auth.registerBusiness(payload);
                        } else {
                          await _auth.updateBusiness(
                            (existing['id'] as num).toInt(),
                            payload,
                          );
                        }
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx, true);
                      } on AuthException catch (e) {
                        setDialogState(() => saving = false);
                        if (dialogCtx.mounted) {
                          ScaffoldMessenger.of(dialogCtx).showSnackBar(
                            SnackBar(content: Text(e.message)),
                          );
                        }
                      }
                    },
              child: Text(saving ? 'Đang lưu...' : 'Lưu'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    taxCtrl.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(existing == null
              ? 'Đã tạo hồ sơ cửa hàng thành công!'
              : 'Đã cập nhật thông tin cửa hàng.'),
        ),
      );
      _load();
    }
  }

  Future<void> _openProductDialog({Map<String, dynamic>? existing}) async {
    final biz = _business;
    if (biz == null) return;
    final bizId = (biz['id'] as num).toInt();

    final nameCtrl =
        TextEditingController(text: existing?['name']?.toString() ?? '');
    final priceCtrl = TextEditingController(
      text: existing != null
          ? ((existing['price'] as num?)?.round().toString() ?? '')
          : '',
    );
    final descCtrl =
        TextEditingController(text: existing?['description']?.toString() ?? '');
    var category = existing?['category']?.toString() ?? 'food';
    if (!_categoryLabels.containsKey(category)) category = 'food';
    var available = existing == null
        ? true
        : (existing['isAvailable'] == 1 || existing['isAvailable'] == true);
    Uint8List? pickedBytes;
    String? pickedMime;
    var removeExistingImage = false;
    final existingImageUrl = _resolveImageUrl(existing?['imageUrl']);
    final picker = ImagePicker();
    final formKey = GlobalKey<FormState>();
    var saving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> pickImage() async {
            try {
              final file = await picker.pickImage(
                source: ImageSource.gallery,
                maxWidth: 1024,
                maxHeight: 1024,
                imageQuality: 82,
              );
              if (file == null) return;
              final bytes = await file.readAsBytes();
              if (bytes.length > 5 * 1024 * 1024) {
                if (dialogCtx.mounted) {
                  ScaffoldMessenger.of(dialogCtx).showSnackBar(
                    const SnackBar(
                        content: Text('Ảnh quá lớn, vui lòng chọn ảnh dưới 5MB.')),
                  );
                }
                return;
              }
              final lower = file.name.toLowerCase();
              final mime = lower.endsWith('.png')
                  ? 'image/png'
                  : (lower.endsWith('.webp') ? 'image/webp' : 'image/jpeg');
              setDialogState(() {
                pickedBytes = bytes;
                pickedMime = mime;
                removeExistingImage = false;
              });
            } catch (_) {
              if (dialogCtx.mounted) {
                ScaffoldMessenger.of(dialogCtx).showSnackBar(
                  const SnackBar(content: Text('Không thể đọc ảnh đã chọn.')),
                );
              }
            }
          }

          final hasPreview = pickedBytes != null ||
              (!removeExistingImage && existingImageUrl != null);

          return AlertDialog(
          title: Text(
            existing == null ? 'Đăng món mới' : 'Chỉnh sửa món',
            style: GoogleFonts.inter(fontWeight: FontWeight.w800),
          ),
          scrollable: true,
          content: SizedBox(
            width: 440,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GestureDetector(
                    onTap: saving ? null : pickImage,
                    child: Container(
                      height: 150,
                      width: double.infinity,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.accent.withValues(alpha: .35),
                        ),
                      ),
                      child: pickedBytes != null
                          ? Image.memory(pickedBytes!, fit: BoxFit.cover)
                          : (!removeExistingImage && existingImageUrl != null)
                              ? Image.network(
                                  existingImageUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Center(
                                    child: Icon(Icons.broken_image_outlined,
                                        color: AppColors.textMuted, size: 32),
                                  ),
                                )
                              : Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.add_a_photo_outlined,
                                      color: AppColors.accent,
                                      size: 32,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Nhấn để tải ảnh đồ ăn / nước uống',
                                      style: GoogleFonts.inter(
                                        color: AppColors.textSecondary,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: saving ? null : pickImage,
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.photo_library_outlined, size: 16),
                        label: Text(hasPreview ? 'Đổi ảnh' : 'Chọn ảnh'),
                      ),
                      if (hasPreview) ...[
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: saving
                              ? null
                              : () => setDialogState(() {
                                    pickedBytes = null;
                                    pickedMime = null;
                                    removeExistingImage = true;
                                  }),
                          icon: const Icon(Icons.delete_outline,
                              size: 16, color: AppColors.error),
                          label: const Text('Xóa ảnh',
                              style: TextStyle(color: AppColors.error)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nameCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Tên món ăn / thức uống *',
                      hintText: 'VD: Cơm tấm sườn, Trà sữa trân châu...',
                      prefixIcon: Icon(Icons.fastfood_outlined),
                    ),
                    validator: (v) => (v?.trim().isEmpty ?? true)
                        ? 'Vui lòng nhập tên món.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    dropdownColor: AppColors.surfaceElevated,
                    decoration: const InputDecoration(
                      labelText: 'Danh mục',
                      prefixIcon: Icon(Icons.category_outlined),
                    ),
                    items: [
                      for (final entry in _categoryLabels.entries)
                        DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => category = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Giá bán (đ) *',
                      hintText: '35000',
                      prefixIcon: Icon(Icons.sell_outlined),
                    ),
                    validator: (v) {
                      final p = double.tryParse(v?.trim() ?? '');
                      if (p == null || p < 0) return 'Giá không hợp lệ.';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: descCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Mô tả sản phẩm (không bắt buộc)',
                      hintText: 'Thành phần, trọng lượng, lưu ý...',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Đang mở bán'),
                    value: available,
                    onChanged: (v) => setDialogState(() => available = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogCtx, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() => saving = true);
                      try {
                        final payload = <String, dynamic>{
                          'name': nameCtrl.text.trim(),
                          'category': category,
                          'price': double.parse(priceCtrl.text.trim()),
                          'description': descCtrl.text.trim(),
                          'isAvailable': available,
                          if (pickedBytes != null)
                            'imageData':
                                'data:${pickedMime ?? 'image/jpeg'};base64,${base64Encode(pickedBytes!)}',
                          if (removeExistingImage && pickedBytes == null)
                            'removeImage': true,
                        };
                        if (existing == null) {
                          await _auth.createBusinessProduct(bizId, payload);
                        } else {
                          await _auth.updateBusinessProduct(
                            bizId,
                            (existing['id'] as num).toInt(),
                            payload,
                          );
                        }
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx, true);
                      } on AuthException catch (e) {
                        setDialogState(() => saving = false);
                        if (dialogCtx.mounted) {
                          ScaffoldMessenger.of(dialogCtx).showSnackBar(
                            SnackBar(content: Text(e.message)),
                          );
                        }
                      }
                    },
              child: Text(saving
                  ? 'Đang lưu...'
                  : (existing == null ? 'Đăng bán' : 'Lưu thay đổi')),
            ),
          ],
        );
        },
      ),
    );
    nameCtrl.dispose();
    priceCtrl.dispose();
    descCtrl.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(existing == null
              ? 'Đã đăng sản phẩm mới thành công!'
              : 'Đã cập nhật sản phẩm.'),
        ),
      );
      _load();
    }
  }

  Future<void> _toggleAvailable(Map<String, dynamic> product) async {
    final bizId = (_business?['id'] as num?)?.toInt();
    if (bizId == null) return;
    final current =
        product['isAvailable'] == 1 || product['isAvailable'] == true;
    try {
      await _auth.updateBusinessProduct(
        bizId,
        (product['id'] as num).toInt(),
        {'isAvailable': !current},
      );
      _load();
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _deleteProduct(Map<String, dynamic> product) async {
    final bizId = (_business?['id'] as num?)?.toInt();
    if (bizId == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa sản phẩm?'),
        content: Text('Bạn có chắc muốn xóa "${product['name']}" khỏi gian hàng?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _auth.deleteBusinessProduct(bizId, (product['id'] as num).toInt());
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Đã xóa sản phẩm.')));
      }
      _load();
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final biz = _business;
    final status = biz?['status']?.toString() ?? 'pending';
    final isActive = status == 'active';
    final statusColor = isActive
        ? AppColors.success
        : (status == 'disabled' ? AppColors.error : AppColors.warning);
    final statusLabel = isActive
        ? 'Đang hoạt động'
        : (status == 'disabled' ? 'Đã tạm khóa' : 'Chờ Admin duyệt');

    final activeProductCount = _products
        .where((p) => p['isAvailable'] == 1 || p['isAvailable'] == true)
        .length;
    final orderCount = (_orderSummary['orderCount'] as num?)?.toInt() ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Greeting ──
        Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: AppDeco.iconBox(
                const Color(0xFF7B2FFF).withValues(alpha: .18),
                radius: 14,
              ),
              child: const Icon(Icons.storefront_rounded,
                  color: Color(0xFF9F67FF), size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    biz?['businessName']?.toString() ??
                        'Xin chào, ${widget.name}',
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    'Quán Đồ ăn & Nước uống (Business)',
                    style: GoogleFonts.inter(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            if (biz != null)
              StatusBadge(label: statusLabel, color: statusColor, small: true),
            IconButton(
              tooltip: 'Tải lại',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded, color: AppColors.accent),
            ),
          ],
        ),
        const SizedBox(height: 18),

        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.accent),
            ),
          )
        else if (_error != null)
          _ErrorPanel(message: _error!, onRetry: _load)
        else if (biz == null)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: AppDeco.glassCard(),
            child: Column(
              children: [
                const Icon(Icons.store_mall_directory_outlined,
                    size: 48, color: AppColors.accent),
                const SizedBox(height: 12),
                Text(
                  'Bạn chưa thiết lập thông tin cửa hàng',
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tạo hồ sơ cửa hàng để bắt đầu đăng bán sản phẩm và gửi hàng cho khách.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => _openCreateOrEditShopDialog(),
                  icon: const Icon(Icons.add_business_rounded),
                  label: const Text('Mở cửa hàng ngay'),
                ),
              ],
            ),
          )
        else ...[
          if (!isActive) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: statusColor.withValues(alpha: .38)),
              ),
              child: Row(
                children: [
                  Icon(Icons.hourglass_top_rounded,
                      color: statusColor, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      status == 'disabled'
                          ? 'Cửa hàng đang bị tạm khóa. Vui lòng liên hệ quản trị viên.'
                          : 'Hồ sơ cửa hàng đang chờ quản trị viên duyệt. Bạn vẫn có thể đăng sẵn sản phẩm ngay bây giờ.',
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // ── Quick Stats ──
          Row(
            children: [
              Expanded(
                child: _bizStatCard(
                  icon: Icons.fastfood_rounded,
                  color: AppColors.accent,
                  value: '$activeProductCount/${_products.length}',
                  label: 'Món đang bán',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _bizStatCard(
                  icon: Icons.percent_rounded,
                  color: AppColors.gold,
                  value:
                      '${_shopCommissionPercent == _shopCommissionPercent.roundToDouble() ? _shopCommissionPercent.round() : _shopCommissionPercent}%',
                  label: 'Phí sàn / món',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _activeTab = 1),
                  child: _bizStatCard(
                    icon: Icons.local_shipping_rounded,
                    color: AppColors.success,
                    value: '$orderCount',
                    label: 'Đơn hàng quán',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // ── Action Buttons ──
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: () => _openProductDialog(),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text(
                  'Đăng món ăn / nước uống',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        const CreateOrderScreen(initialCategory: 'delivery'),
                  ),
                ),
                icon: const Icon(Icons.local_shipping_outlined, size: 18),
                label: const Text('Tạo đơn giao cho khách'),
              ),
              OutlinedButton.icon(
                onPressed: () => _openCreateOrEditShopDialog(existing: biz),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Sửa thông tin shop'),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // ── Tab Switcher: Thực đơn vs Đơn đặt món ──
          Row(
            children: [
              ChoiceChip(
                label: Text('Thực đơn của quán (${_products.length})'),
                selected: _activeTab == 0,
                onSelected: (_) => setState(() => _activeTab = 0),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text('Đơn đặt món (${_orders.length})'),
                selected: _activeTab == 1,
                onSelected: (_) => setState(() => _activeTab = 1),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (_activeTab == 1) ...[
            if (_orders.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: AppDeco.card(),
                child: Column(
                  children: [
                    Icon(Icons.receipt_long_outlined,
                        color: AppColors.textMuted, size: 38),
                    const SizedBox(height: 10),
                    Text(
                      'Chưa có đơn đặt món nào',
                      style: GoogleFonts.inter(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Khi khách đặt món từ quán của bạn, đơn sẽ hiện ở đây và shipper gần nhất (trong 5km) sẽ tự động nhận giao.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        color: AppColors.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              ..._orders
                  .take(_visibleOrdersCount)
                  .map((ord) => _buildBizOrderCard(biz, ord)),
              if (_orders.length > _visibleOrdersCount ||
                  _visibleOrdersCount > 5)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_orders.length > _visibleOrdersCount)
                        OutlinedButton.icon(
                          onPressed: () =>
                              setState(() => _visibleOrdersCount += 5),
                          icon: const Icon(Icons.expand_more_rounded, size: 18),
                          label: Text(
                              'Xem thêm (còn ${_orders.length - _visibleOrdersCount} đơn)'),
                        ),
                      if (_orders.length > _visibleOrdersCount &&
                          _visibleOrdersCount > 5)
                        const SizedBox(width: 8),
                      if (_visibleOrdersCount > 5)
                        TextButton.icon(
                          onPressed: () =>
                              setState(() => _visibleOrdersCount = 5),
                          icon: const Icon(Icons.expand_less_rounded, size: 18),
                          label: const Text('Thu gọn'),
                        ),
                    ],
                  ),
                ),
            ],
          ] else ...[
          // ── Product List ──
          Row(
            children: [
              Expanded(
                child: SectionTitle('Thực đơn của quán (${_products.length})'),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (_products.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: AppDeco.card(),
              child: Column(
                children: [
                  Icon(Icons.add_shopping_cart_rounded,
                      color: AppColors.textMuted, size: 38),
                  const SizedBox(height: 10),
                  Text(
                    'Chưa có món ăn / nước uống nào được đăng',
                    style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Nhấn "Đăng món ăn / nước uống" ở trên để thêm món đầu tiên cho quán của bạn.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            )
          else
            ..._products.map((product) {
              final avail = product['isAvailable'] == 1 ||
                  product['isAvailable'] == true;
              final cat = product['category']?.toString() ?? 'food';
              final catLabel = _categoryLabels[cat] ?? 'Đồ ăn';
              final price = (product['price'] as num?) ?? 0;
              final netPrice = (product['netPrice'] as num?) ??
                  (price * (1 - _shopCommissionPercent / 100)).round();
              final desc = product['description']?.toString().trim() ?? '';
              final imgUrl = _resolveImageUrl(product['imageUrl']);

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: AppDeco.card(radius: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      clipBehavior: Clip.antiAlias,
                      decoration: AppDeco.iconBox(
                        (avail ? AppColors.accent : AppColors.textMuted)
                            .withValues(alpha: .15),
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
                                color: avail
                                    ? AppColors.accent
                                    : AppColors.textMuted,
                                size: 24,
                              ),
                            )
                          : Icon(
                              cat == 'drink'
                                  ? Icons.local_cafe_rounded
                                  : Icons.fastfood_rounded,
                              color:
                                  avail ? AppColors.accent : AppColors.textMuted,
                              size: 24,
                            ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  product['name']?.toString() ?? '',
                                  style: GoogleFonts.inter(
                                    color: AppColors.textPrimary,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Text(
                                _fmtVnd(price),
                                style: GoogleFonts.inter(
                                  color: AppColors.accent,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              StatusBadge(
                                label: catLabel,
                                color: AppColors.info,
                                small: true,
                              ),
                              StatusBadge(
                                label: avail ? 'Đang bán' : 'Tạm ẩn',
                                color: avail
                                    ? AppColors.success
                                    : AppColors.textMuted,
                                small: true,
                              ),
                              Text(
                                'Quán nhận: ${_fmtVnd(netPrice)}',
                                style: GoogleFonts.inter(
                                  color: AppColors.success,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          if (desc.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              desc,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _toggleAvailable(product),
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                icon: Icon(
                                  avail
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 15,
                                ),
                                label: Text(
                                  avail ? 'Tạm ẩn' : 'Mở bán lại',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _openProductDialog(existing: product),
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                icon: const Icon(Icons.edit_outlined, size: 15),
                                label: const Text('Sửa',
                                    style: TextStyle(fontSize: 12)),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => _deleteProduct(product),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.error,
                                  side: BorderSide(
                                    color: AppColors.error.withValues(alpha: .4),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                ),
                                icon:
                                    const Icon(Icons.delete_outline, size: 15),
                                label: const Text('Xóa',
                                    style: TextStyle(fontSize: 12)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ],
    );
  }

  Widget _buildBizOrderCard(
      Map<String, dynamic> biz, Map<String, dynamic> ord) {
    final bizId = (biz['id'] as num).toInt();
    final orderId = (ord['id'] as num).toInt();
    final code = (ord['orderCode'] ?? '#$orderId').toString();
    final status = (ord['currentStatus'] ?? ord['status'] ?? '').toString();
    final (statusLabel, statusColor) = switch (status) {
      'pending_assignment' || 'searching_driver' => (
          'Đang tìm shipper (5km)',
          AppColors.warning,
        ),
      'driver_proposed' => ('Đang chờ shipper nhận', AppColors.warning),
      'driver_accepted' || 'pickup_in_progress' => (
          'Shipper đang đến quán lấy món',
          AppColors.info,
        ),
      'picked_up' || 'delivery_in_progress' => (
          'Shipper đang giao cho khách',
          AppColors.accent,
        ),
      'delivered' => ('Giao thành công', AppColors.success),
      'cancelled' => ('Đã hủy', AppColors.error),
      _ => (status, AppColors.textSecondary),
    };
    final canTrack = const {
      'driver_accepted',
      'pickup_in_progress',
      'picked_up',
      'delivery_in_progress',
    }.contains(status);
    final desc = (ord['packageDescription'] ?? '').toString().trim();
    final custName = (ord['deliveryContactName'] ?? 'Khách hàng').toString();
    final custPhone = (ord['deliveryContactPhone'] ?? '').toString().trim();
    final deliveryAddr = (ord['deliveryAddress'] ?? '').toString().trim();
    final driverName = (ord['driverName'] ?? '').toString().trim();
    final driverPlate = (ord['driverPlate'] ?? '').toString().trim();
    final driverPhone = (ord['driverPhone'] ?? '').toString().trim();
    final shopPayout = (ord['shopPayoutAmount'] as num?)?.toDouble() ?? 0;
    final shopPct = (ord['shopCommissionPercent'] as num?)?.toDouble() ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: AppDeco.card(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  code,
                  style: GoogleFonts.inter(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              StatusBadge(label: statusLabel, color: statusColor, small: true),
            ],
          ),
          if (desc.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                desc,
                style: GoogleFonts.inter(
                  color: AppColors.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (shopPayout > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Thực nhận từ shipper (đã trừ ${shopPct.toStringAsFixed(shopPct % 1 == 0 ? 0 : 1)}% sàn): ${_fmtVnd(shopPayout)}',
              style: GoogleFonts.inter(
                color: AppColors.success,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'Khách nhận: $custName${custPhone.isNotEmpty ? ' · $custPhone' : ''}',
            style: GoogleFonts.inter(
              color: AppColors.textSecondary,
              fontSize: 12.5,
            ),
          ),
          if (deliveryAddr.isNotEmpty)
            Text(
              'Giao đến: $deliveryAddr',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          if (driverName.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Shipper: $driverName${driverPlate.isNotEmpty ? ' ($driverPlate)' : ''}${driverPhone.isNotEmpty ? ' · $driverPhone' : ''}',
              style: GoogleFonts.inter(
                color: AppColors.accent,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (canTrack) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => _BusinessLiveTrackScreen(
                        businessId: bizId,
                        orderId: orderId,
                        initialOrder: ord,
                      ),
                    ),
                  ).then((_) => _load());
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.my_location_rounded, size: 17),
                label: const Text(
                  'Theo dõi vị trí shipper',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _bizStatCard({
    required IconData icon,
    required Color color,
    required String value,
    required String label,
  }) =>
      Container(
        padding: const EdgeInsets.all(14),
        decoration: AppDeco.card(radius: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: AppDeco.iconBox(color.withValues(alpha: .16)),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: GoogleFonts.inter(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                color: AppColors.textSecondary,
                fontSize: 11.5,
              ),
            ),
          ],
        ),
      );
}

class _BusinessLiveTrackScreen extends StatefulWidget {
  const _BusinessLiveTrackScreen({
    required this.businessId,
    required this.orderId,
    required this.initialOrder,
  });

  final int businessId;
  final int orderId;
  final Map<String, dynamic> initialOrder;

  @override
  State<_BusinessLiveTrackScreen> createState() =>
      _BusinessLiveTrackScreenState();
}

class _BusinessLiveTrackScreenState extends State<_BusinessLiveTrackScreen> {
  final _auth = AuthService();
  late Map<String, dynamic> _order = Map<String, dynamic>.from(widget.initialOrder);
  Timer? _poller;

  @override
  void initState() {
    super.initState();
    _refresh();
    _poller = Timer.periodic(const Duration(seconds: 3), (_) => _refresh());
  }

  @override
  void dispose() {
    _poller?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final res = await _auth.businessOrderDetail(
          widget.businessId, widget.orderId);
      if (!mounted) return;
      final ord = res['order'];
      if (ord is Map) {
        setState(() => _order = Map<String, dynamic>.from(ord));
      }
    } catch (_) {
      // Keep last known position
    }
  }

  double? _toDouble(dynamic v) => v == null ? null : double.tryParse(v.toString());

  @override
  Widget build(BuildContext context) {
    final code = (_order['orderCode'] ?? '#${widget.orderId}').toString();
    final status =
        (_order['currentStatus'] ?? _order['status'] ?? '').toString();
    final goingToPickup =
        status == 'driver_accepted' || status == 'pickup_in_progress';
    final statusLabel = switch (status) {
      'driver_accepted' || 'pickup_in_progress' => 'Shipper đang đến quán',
      'picked_up' || 'delivery_in_progress' => 'Đang giao món cho khách',
      'delivered' => 'Giao thành công',
      'cancelled' => 'Đã hủy',
      _ => 'Đang tìm shipper',
    };
    final statusColor = switch (status) {
      'delivered' => AppColors.success,
      'cancelled' => AppColors.error,
      'picked_up' || 'delivery_in_progress' => AppColors.accent,
      _ => AppColors.info,
    };
    final driverLat = _toDouble(_order['driverLatitude']);
    final driverLon = _toDouble(_order['driverLongitude']);
    final driverName = (_order['driverName'] ?? '').toString().trim();
    final driverPlate = (_order['driverPlate'] ?? '').toString().trim();

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: AppColors.surfaceCard,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Theo dõi shipper giao món',
                            style: GoogleFonts.inter(
                              color: AppColors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            code,
                            style: GoogleFonts.inter(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusBadge(
                        label: statusLabel, color: statusColor, small: true),
                    IconButton(
                      tooltip: 'Cập nhật ngay',
                      onPressed: _refresh,
                      icon: const Icon(Icons.refresh_rounded,
                          color: AppColors.accent),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: DeliveryRouteCard(
                pickupTitle: 'Quán của bạn',
                pickupAddress: (_order['pickupAddress'] ?? '').toString(),
                deliveryTitle:
                    (_order['deliveryContactName'] ?? 'Khách nhận').toString(),
                deliveryAddress: (_order['deliveryAddress'] ?? '').toString(),
                status: status,
                driverName: driverName.isEmpty ? null : driverName,
                driverPlate: driverPlate.isEmpty ? null : driverPlate,
                navigationPreview: false,
                customerOverview: true,
                fillViewport: true,
                pickupPinLabel: 'QUÁN ĂN',
                deliveryPinLabel: 'KHÁCH NHẬN',
                pickupLatitude: _toDouble(_order['pickupLatitude']),
                pickupLongitude: _toDouble(_order['pickupLongitude']),
                deliveryLatitude: _toDouble(_order['deliveryLatitude']),
                deliveryLongitude: _toDouble(_order['deliveryLongitude']),
                driverLatitude: driverLat,
                driverLongitude: driverLon,
                followDriver: false,
              ),
            ),
            Material(
              color: AppColors.surfaceCard,
              elevation: 8,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: AppDeco.iconBox(
                            AppColors.accent.withValues(alpha: .15),
                            radius: 12,
                          ),
                          child: const Icon(Icons.delivery_dining_rounded,
                              color: AppColors.accent, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                driverName.isNotEmpty
                                    ? driverName
                                    : 'Shipper đang phục vụ đơn',
                                style: GoogleFonts.inter(
                                  color: AppColors.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (driverPlate.isNotEmpty)
                                Text(
                                  driverPlate,
                                  style: GoogleFonts.inter(
                                    color: AppColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        StatusBadge(
                          label: driverLat != null
                              ? 'Mô phỏng vị trí'
                              : 'Đang định vị',
                          color: AppColors.accent,
                          small: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      goingToPickup
                          ? 'Shipper đang trên đường đến quán lấy món'
                          : 'Shipper đang giao món tới khách hàng',
                      style: GoogleFonts.inter(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
