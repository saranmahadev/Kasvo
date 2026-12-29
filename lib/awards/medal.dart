import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import '../domain/awards.dart';

const _icons = {
  'first_coin': Icons.paid_outlined,
  'name_tag': Icons.badge_outlined,
  'safety_net': Icons.shield_outlined,
  'dream_big': Icons.auto_awesome_outlined,
  'game_plan': Icons.checklist,
  'open_book': Icons.menu_book_outlined,
  'warming_up': Icons.local_fire_department_outlined,
  'on_a_roll': Icons.trending_up,
  'unstoppable': Icons.bolt,
  'year_of_clarity': Icons.wb_sunny_outlined,
  'thousand_days': Icons.diamond_outlined,
  'comeback': Icons.replay,
  'seed_saver': Icons.spa_outlined,
  'halfway': Icons.timelapse,
  'goal_getter': Icons.flag_outlined,
  'umbrella': Icons.beach_access_outlined,
  'storm_proof': Icons.thunderstorm_outlined,
  'steady_saver': Icons.savings_outlined,
  'on_target': Icons.gps_fixed,
  'hat_trick': Icons.filter_3,
  'sensei': Icons.school_outlined,
  'quiet_day': Icons.nightlight_outlined,
  'zen_wallet': Icons.self_improvement,
  'cool_head': Icons.ac_unit,
  'bill_ninja': Icons.event_available_outlined,
  'never_late': Icons.alarm_on,
  'card_clear': Icons.credit_score_outlined,
  'chain_breaker': Icons.link_off,
  'square_deal': Icons.handshake_outlined,
  'fair_splitter': Icons.pie_chart_outline,
  'tidy_desk': Icons.inbox_outlined,
  'all_sorted': Icons.done_all,
  'honest_critic': Icons.thumbs_up_down_outlined,
  'true_balance': Icons.balance,
  'paper_trail': Icons.receipt_long_outlined,
  'vault_keeper': Icons.lock_clock_outlined,
};

/// The round badge of an award: coloured once earned, plain until then.
class Medal extends StatelessWidget {
  const Medal(this.award, {super.key, required this.earned, this.size = 44});

  final Award award;
  final bool earned;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (mark, tile) = t.categories[award.group.index * 2];
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: earned ? tile : null,
          border: Border.all(color: earned ? mark : t.hairline, width: 2),
        ),
        child: Icon(
          _icons[award.id],
          size: size * 0.5,
          color: earned ? mark : t.inkMuted,
        ),
      ),
    );
  }
}
