import '../app.dart' show Scholarship, StudentProfile;

class EligibilityResult {
  const EligibilityResult({
    required this.isEligible,
    required this.score,
    required this.matches,
    required this.blockers,
  });

  final bool isEligible;
  final int score;
  final List<String> matches;
  final List<String> blockers;
}

class ScholarshipMatch {
  const ScholarshipMatch({required this.scholarship, required this.result});
  final Scholarship scholarship;
  final EligibilityResult result;
}

class EligibilityEngine {
  const EligibilityEngine._();

  static EligibilityResult evaluate(
      StudentProfile profile, Scholarship scheme) {
    final matches = <String>[];
    final blockers = <String>[];
    var checkedRules = 0;
    var passedRules = 0;

    void check({
      required bool passes,
      required String match,
      required String blocker,
    }) {
      checkedRules++;
      if (passes) {
        passedRules++;
        matches.add(match);
      } else {
        blockers.add(blocker);
      }
    }

    if (scheme.eligibleCourses.isNotEmpty) {
      final passes = scheme.eligibleCourses.any(
        (course) => profile.course.toLowerCase().contains(course.toLowerCase()),
      );
      check(
        passes: passes,
        match: 'Course matches',
        blocker: 'Available for: ${scheme.eligibleCourses.join(', ')}',
      );
    }
    if (scheme.eligibleCategories.isNotEmpty) {
      check(
        passes: _contains(scheme.eligibleCategories, profile.category),
        match: '${profile.category} category accepted',
        blocker: 'Category not eligible',
      );
    }
    if (scheme.eligibleStates.isNotEmpty) {
      check(
        passes: _contains(scheme.eligibleStates, profile.state),
        match: '${profile.state} domicile accepted',
        blocker: 'Domicile not eligible',
      );
    }
    if (scheme.eligibleGenders.isNotEmpty) {
      check(
        passes: _contains(scheme.eligibleGenders, profile.gender),
        match: '${profile.gender} students accepted',
        blocker: 'This scheme has a gender requirement',
      );
    }
    if (scheme.maxAnnualIncome != null) {
      check(
        passes: _incomeValue(profile.annualIncome) <= scheme.maxAnnualIncome!,
        match: 'Income is within limit',
        blocker: 'Family income must be ≤ ₹${scheme.maxAnnualIncome}',
      );
    }
    if (scheme.minimumMarks != null) {
      check(
        passes: profile.marks >= scheme.minimumMarks!,
        match: 'Marks meet requirement',
        blocker:
            'Minimum ${scheme.minimumMarks!.toStringAsFixed(0)}% marks required',
      );
    }

    final score =
        checkedRules == 0 ? 100 : (passedRules * 100 / checkedRules).round();
    return EligibilityResult(
      isEligible: blockers.isEmpty,
      score: score,
      matches: matches,
      blockers: blockers,
    );
  }

  static List<ScholarshipMatch> eligibleFor(
    StudentProfile profile,
    Iterable<Scholarship> schemes,
  ) {
    final results = schemes
        .map((scheme) => ScholarshipMatch(
              scholarship: scheme,
              result: evaluate(profile, scheme),
            ))
        .where((match) => match.result.isEligible)
        .toList();
    results.sort((a, b) => b.result.score.compareTo(a.result.score));
    return results;
  }

  static bool _contains(Iterable<String> values, String value) => values
      .map((item) => item.toLowerCase())
      .contains(value.trim().toLowerCase());

  static int _incomeValue(String value) =>
      int.tryParse(value.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
}
