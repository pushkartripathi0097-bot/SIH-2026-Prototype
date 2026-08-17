import 'package:flutter_test/flutter_test.dart';
import 'package:scholar_setu/app.dart';
import 'package:scholar_setu/services/eligibility_engine.dart';

void main() {
  const profile = StudentProfile(
    name: 'Aarav Kumar',
    course: 'B.Tech, Computer Science',
    year: '2nd Year',
    state: 'Uttar Pradesh',
    category: 'General',
    gender: 'Male',
    marks: 82,
    annualIncome: '₹1,80,000 per year',
  );

  test('matches schemes only when every configured eligibility rule passes', () {
    final matches = EligibilityEngine.eligibleFor(profile, scholarships);
    final ids = matches.map((match) => match.scholarship.id);

    expect(ids, containsAll(['nsp', 'inspire', 'up']));
    expect(ids, isNot(contains('pragati')));
    expect(ids, isNot(contains('maulana')));
  });

  test('explains why a scholarship is not eligible', () {
    final pragati = scholarships.firstWhere((scheme) => scheme.id == 'pragati');
    final result = EligibilityEngine.evaluate(profile, pragati);

    expect(result.isEligible, isFalse);
    expect(result.blockers, contains('This scheme has a gender requirement'));
  });
}
