import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  final _auth = AuthService();
  Future<Map<String, dynamic>>? _walletFuture;

  @override
  void initState() {
    super.initState();
    _walletFuture = _loadWallet();
  }

  Future<Map<String, dynamic>> _loadWallet() async {
    try {
      return await _auth.getWallet();
    } catch (e) {
      throw Exception('Không thể tải thông tin ví: $e');
    }
  }

  void _refresh() => setState(() => _walletFuture = _loadWallet());

  Future<void> _showDepositDialog() async {
    final amountCtrl = TextEditingController();
    final result = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surfaceElevated,
        title: Text('Nạp tiền vào ví', style: GoogleFonts.inter(fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nhập số tiền cần nạp (10,000đ - 500,000,000đ)', 
              style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary)),
            const SizedBox(height: 16),
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              style: GoogleFonts.inter(color: AppColors.textPrimary),
              decoration: InputDecoration(
                labelText: 'Số tiền (VNĐ)',
                hintText: 'VD: 100000',
                prefixIcon: const Icon(Icons.attach_money),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildQuickAmount('50,000đ', 50000, amountCtrl),
                _buildQuickAmount('100,000đ', 100000, amountCtrl),
                _buildQuickAmount('200,000đ', 200000, amountCtrl),
                _buildQuickAmount('500,000đ', 500000, amountCtrl),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Hủy', style: GoogleFonts.inter(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () {
              final amount = double.tryParse(amountCtrl.text.trim());
              if (amount != null && amount >= 10000 && amount <= 500000000) {
                Navigator.pop(context, amount);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Số tiền không hợp lệ')),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF7B2FFF)),
            child: Text('Tiếp tục', style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (result != null) {
      await _processDeposit(result);
    }
  }

  Widget _buildQuickAmount(String label, double amount, TextEditingController ctrl) {
    return InkWell(
      onTap: () => ctrl.text = amount.toStringAsFixed(0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF7B2FFF).withOpacity(0.3)),
        ),
        child: Text(label, style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF7B2FFF), fontWeight: FontWeight.w600)),
      ),
    );
  }

  Future<void> _processDeposit(double amount) async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );

      final result = await _auth.createDeposit(amount);
      Navigator.pop(context); // Close loading

      final paymentUrl = result['paymentUrl'] as String?;
      if (paymentUrl != null) {
        // Hiển thị dialog với link thanh toán
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: AppColors.surfaceElevated,
            title: Text('Chuyển đến VNPay', style: GoogleFonts.inter(fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.payment, size: 64, color: Color(0xFF7B2FFF)),
                const SizedBox(height: 16),
                Text(
                  'Vui lòng sao chép link bên dưới và dán vào trình duyệt để thanh toán qua VNPay',
                  style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(
                    paymentUrl,
                    style: GoogleFonts.robotoMono(fontSize: 11, color: AppColors.textPrimary),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _refresh();
                },
                child: Text('Đóng', style: GoogleFonts.inter(color: AppColors.textSecondary)),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      Navigator.pop(context); // Close loading
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi: $e')),
      );
    }
  }

  String _formatVnd(num amount) {
    final s = amount.round().toString();
    return '${s.replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')} đ';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: Text('Ví của tôi', style: GoogleFonts.inter(fontWeight: FontWeight.w800)),
        backgroundColor: AppColors.surface,
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: AppGradients.background),
        child: FutureBuilder<Map<String, dynamic>>(
          future: _walletFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Text('Lỗi: ${snapshot.error}'));
            }

            final wallet = snapshot.data!;
            final balance = (wallet['balance'] as num?)?.toDouble() ?? 0.0;
            final transactions = (wallet['transactions'] as List?)?.cast<Map<String, dynamic>>() ?? [];

            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF7B2FFF), Color(0xFFB347FF)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.account_balance_wallet, color: Colors.white, size: 32),
                        const SizedBox(height: 16),
                        Text('Số dư', style: GoogleFonts.inter(color: Colors.white70, fontSize: 13)),
                        Text(
                          _formatVnd(balance),
                          style: GoogleFonts.inter(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton(
                          onPressed: () => _showDepositDialog(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.add_circle_outline, color: Color(0xFF7B2FFF)),
                              const SizedBox(width: 8),
                              Text('Nạp tiền', style: GoogleFonts.inter(color: Color(0xFF7B2FFF), fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Lịch sử giao dịch
                  Text(
                    'Lịch sử giao dịch',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  
                  if (transactions.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Center(
                        child: Column(
                          children: [
                            const Icon(Icons.receipt_long_outlined, size: 48, color: AppColors.textSecondary),
                            const SizedBox(height: 12),
                            Text(
                              'Chưa có giao dịch nào',
                              style: GoogleFonts.inter(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...transactions.map((tx) {
                      final type = tx['type'] as String;
                      final amount = (tx['amount'] as num?)?.toDouble() ?? 0.0;
                      final desc = (tx['description'] as String? ?? '')
                          .replaceAll(
                              RegExp(r'\s*\(đã trừ \d+% chiết khấu\)'), '');
                      final createdAt = tx['createdAt'] as String? ?? '';
                      final status = tx['status'] as String? ?? 'completed';
                      
                      IconData icon;
                      Color color;
                      String prefix;
                      
                      switch (type) {
                        case 'deposit':
                          icon = Icons.add_circle;
                          color = Colors.green;
                          prefix = '+';
                          break;
                        case 'payment':
                          icon = Icons.payment;
                          color = Colors.red;
                          prefix = '-';
                          break;
                        case 'bonus':
                          icon = Icons.card_giftcard;
                          color = Colors.orange;
                          prefix = '+';
                          break;
                        case 'refund':
                          icon = Icons.refresh;
                          color = Colors.blue;
                          prefix = '+';
                          break;
                        default:
                          icon = Icons.receipt;
                          color = AppColors.textSecondary;
                          prefix = '';
                      }
                      
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: color.withOpacity(0.2)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: color.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(icon, color: color, size: 24),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    desc,
                                    style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    createdAt,
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '$prefix${_formatVnd(amount)}',
                                  style: GoogleFonts.inter(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: color,
                                  ),
                                ),
                                if (status != 'completed')
                                  Container(
                                    margin: const EdgeInsets.only(top: 4),
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: status == 'pending' ? Colors.orange : Colors.red,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      status == 'pending' ? 'Đang xử lý' : 'Thất bại',
                                      style: GoogleFonts.inter(fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
