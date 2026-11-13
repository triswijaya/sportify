import 'package:flutter/material.dart';

import '../../../core/popups.dart';
import '../../../core/theme.dart';
import '../../profile/data/models.dart';
import '../data/candidate.dart';

/// One person in the deck. There are no photos yet (they need file storage), so the
/// card shows an initial on the brand colours.
class CandidateCard extends StatelessWidget {
  const CandidateCard({super.key, required this.candidate});

  final Candidate candidate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final initial = candidate.displayName.isEmpty ? '?' : candidate.displayName.characters.first.toUpperCase();

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [SportifyColors.navy, SportifyColors.blue],
          ),
        ),
        child: Stack(
          children: [
            Align(
              alignment: const Alignment(0, -0.45),
              child: CircleAvatar(
                radius: 64,
                backgroundColor: SportifyColors.lime,
                child: Text(
                  initial,
                  style: theme.textTheme.displayMedium?.copyWith(
                    color: SportifyColors.navy,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            // Darkens the lower part so the name stays readable.
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0x00000000), Color(0x26000000), Color(0xBF000000), Color(0xE0000000)],
                    stops: [0, 0.40, 0.60, 0.85, 1],
                  ),
                ),
              ),
            ),
            Positioned(top: 16, right: 16, child: _ScoreBadge(score: candidate.score)),
            Positioned(
              left: 22,
              right: 22,
              bottom: 22,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    candidate.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SportifyColors.cream,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                  Text(
                    '@${candidate.username}',
                    style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  if (candidate.bio != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      candidate.bio!,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final sport in candidate.sports)
                        _Pill(text: sportLabel(sport), color: Colors.white.withValues(alpha: 0.18), textColor: Colors.white),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Badminton · Casual"
String sportLabel(CandidateSport sport) => '${sport.name} · ${sport.level.label}';

class _ScoreBadge extends StatelessWidget {
  const _ScoreBadge({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) => _Pill(
        text: '$score% match',
        color: SportifyColors.lime,
        textColor: SportifyColors.navy,
        bold: true,
      );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color, required this.textColor, this.bold = false});

  final String text;
  final Color color;
  final Color textColor;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(16)),
      child: Text(
        text,
        style: TextStyle(color: textColor, fontSize: 13, fontWeight: bold ? FontWeight.w800 : FontWeight.w600),
      ),
    );
  }
}

/// The full profile of one person, from the "View profile" button.
Future<void> showCandidateDetails(BuildContext context, Candidate candidate) {
  return showDarkSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      final theme = Theme.of(context);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(candidate.displayName, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              Text('@${candidate.username}', style: theme.textTheme.bodyMedium),
              if (candidate.bio != null) ...[
                const SizedBox(height: 12),
                Text(candidate.bio!),
              ],
              const SizedBox(height: 20),
              Text('Sports', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final sport in candidate.sports) Chip(label: Text(sportLabel(sport)))],
              ),
              const SizedBox(height: 20),
              Text('Goals', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final goal in candidate.goals) Chip(label: Text(goal.label))],
              ),
            ],
          ),
        ),
      );
    },
  );
}
