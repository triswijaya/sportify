import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/venue.dart';
import '../state/venue_providers.dart';

const _navy = Color(0xFF001F3E);
const _cream = Color(0xFFF6F8EC);
const _lime = Color(0xFFDBE64C);
const _blue = Color(0xFF1E4990);
const _amber = Color(0xFFF59E0B);

/// Places to play: a row of photo cards to swipe on a phone, a grid where there is room. Shows nothing when there are
/// no venues, and a short retry note when they could not be loaded.
class VenuesSection extends ConsumerWidget {
  const VenuesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final venues = ref.watch(venuesProvider);

    if (venues.hasError && !venues.hasValue) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            Text('Tidak bisa memuat venue.', style: TextStyle(color: _cream.withValues(alpha: 0.45), fontSize: 13)),
            TextButton(
              key: const Key('dash-venues-retry'),
              onPressed: () => ref.invalidate(venuesProvider),
              style: TextButton.styleFrom(foregroundColor: _lime),
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }
    final list = venues.value;
    if (list == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
          height: 210,
          decoration: BoxDecoration(color: _cream.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(18)),
        ),
      );
    }
    if (list.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth >= 700) {
          final inner = box.maxWidth - 40;
          final columns = inner >= 900 ? 3 : 2;
          final cardWidth = (inner - 12 * (columns - 1)) / columns;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final v in list)
                  SizedBox(
                    width: cardWidth,
                    child: VenueCard(venue: v),
                  ),
              ],
            ),
          );
        }
        return SingleChildScrollView(
          key: const Key('dash-venues-row'),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final v in list) ...[SizedBox(width: 250, child: VenueCard(venue: v)), const SizedBox(width: 12)],
            ],
          ),
        );
      },
    );
  }
}

class VenueCard extends StatelessWidget {
  const VenueCard({super.key, required this.venue});

  final Venue venue;

  @override
  Widget build(BuildContext context) {
    final reviews = venue.reviewCount == 1 ? '1 ulasan' : '${venue.reviewCount} ulasan';
    return Semantics(
      container: true,
      label:
          '${venue.name}, ${venue.area}. Rating ${venue.rating.toStringAsFixed(1)} dari $reviews. Buka ${venue.hours}.',
      excludeSemantics: true,
      child: Container(
        key: Key('venue-${venue.slug}'),
        decoration: BoxDecoration(
          color: _cream,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 8))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Image.asset(
                    venue.imageAsset,
                    fit: BoxFit.cover,
                    cacheWidth: 700,
                    width: double.infinity,
                    errorBuilder: (_, _, _) => const ColoredBox(color: _blue),
                  ),
                ),
                Positioned(
                  left: 10,
                  top: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: _navy.withValues(alpha: 0.82),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.place, size: 10, color: _lime),
                        const SizedBox(width: 4),
                        Text(
                          venue.area,
                          style: const TextStyle(color: _cream, fontSize: 10.5, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    venue.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _navy,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded, size: 14, color: _amber),
                      const SizedBox(width: 3),
                      Text(
                        venue.rating.toStringAsFixed(1),
                        style: const TextStyle(color: _navy, fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      Flexible(
                        child: Text(
                          ' ($reviews)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: _navy.withValues(alpha: 0.5), fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.schedule, size: 12, color: _blue),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          venue.hours,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: _blue, fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                      ),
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
