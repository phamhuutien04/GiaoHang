part of '../dashboard_screen.dart';

// ─── Error Panel ──────────────────────────────────────────────────────────────
class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: AppDeco.card(),
        child: Row(children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 20),
          const SizedBox(width: 12),
          Expanded(child: Text(message, style: GoogleFonts.inter(color: AppColors.textSecondary))),
          TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, color: AppColors.accent, size: 16),
              label: Text('Thử lại', style: GoogleFonts.inter(color: AppColors.accent))),
        ]),
      );
}
