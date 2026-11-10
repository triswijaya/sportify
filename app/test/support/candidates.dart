import 'package:sportify/features/profile/data/models.dart';
import 'package:sportify/features/swipe/data/candidate.dart';

/// A made-up person for the swipe deck.
Candidate candidate(String id, {String? name, int score = 80, String? bio}) => Candidate(
      id: id,
      username: 'user_$id',
      displayName: name ?? 'Person $id',
      bio: bio,
      goals: const [PlayGoal.justForFun, PlayGoal.hostGames],
      sports: const [
        CandidateSport(slug: 'badminton', name: 'Badminton', level: SkillLevel.intermediate),
        CandidateSport(slug: 'running', name: 'Running', level: SkillLevel.beginner),
      ],
      score: score,
    );
