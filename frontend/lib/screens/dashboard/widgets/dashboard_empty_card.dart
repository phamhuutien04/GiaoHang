part of '../dashboard_screen.dart';

// ─── Empty Card ───────────────────────────────────────────────────────────────
class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: AppDeco.card(),
        child: Row(children: [
          Icon(icon, color: AppColors.textMuted, size: 20),
          const SizedBox(width: 12),
          Expanded(
              child: Text(text,
                  style:
                      GoogleFonts.inter(color: AppColors.textMuted, fontSize: 13))),
        ]),
      );
}
