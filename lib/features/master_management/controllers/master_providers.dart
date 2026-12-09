import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/concentration.dart';
import '../../../models/course.dart';
import '../../../models/study_program.dart';
import '../../../repositories/master_repository.dart';

class CourseFilter {
  const CourseFilter({
    required this.studyProgramId,
    required this.concentrationId,
    required this.cohortYear,
    required this.semester,
    this.activeOnly = false,
  });

  final String studyProgramId;
  final String concentrationId;
  final int cohortYear;
  final int semester;
  final bool activeOnly;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CourseFilter &&
          studyProgramId == other.studyProgramId &&
          concentrationId == other.concentrationId &&
          cohortYear == other.cohortYear &&
          semester == other.semester &&
          activeOnly == other.activeOnly;

  @override
  int get hashCode => Object.hash(
        studyProgramId,
        concentrationId,
        cohortYear,
        semester,
        activeOnly,
      );
}

final allStudyProgramsProvider =
    FutureProvider<List<StudyProgram>>((ref) async {
  return ref.watch(masterRepositoryProvider).fetchStudyPrograms();
});

final activeStudyProgramsProvider =
    FutureProvider<List<StudyProgram>>((ref) async {
  return ref
      .watch(masterRepositoryProvider)
      .fetchStudyPrograms(activeOnly: true);
});

final concentrationsByProgramProvider =
    FutureProvider.family<List<Concentration>, String>((ref, programId) async {
  return ref
      .watch(masterRepositoryProvider)
      .fetchConcentrations(studyProgramId: programId);
});

final activeConcentrationsByProgramProvider =
    FutureProvider.family<List<Concentration>, String>((ref, programId) async {
  return ref
      .watch(masterRepositoryProvider)
      .fetchConcentrations(studyProgramId: programId, activeOnly: true);
});

final coursesByFilterProvider =
    FutureProvider.family<List<Course>, CourseFilter>((ref, filter) async {
  return ref.watch(masterRepositoryProvider).fetchCourses(
        studyProgramId: filter.studyProgramId,
        concentrationId: filter.concentrationId,
        cohortYear: filter.cohortYear,
        semester: filter.semester,
        activeOnly: filter.activeOnly,
      );
});
