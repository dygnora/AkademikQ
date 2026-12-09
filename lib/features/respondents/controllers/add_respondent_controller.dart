import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_constants.dart';
import '../../../models/respondent.dart';
import '../../../repositories/respondent_repository.dart';
import '../../dashboard/screens/dashboard_screen.dart';

class AddRespondentState {
  const AddRespondentState({
    this.isSubmitting = false,
    this.errorMessage,
  });

  final bool isSubmitting;
  final String? errorMessage;

  AddRespondentState copyWith({
    bool? isSubmitting,
    String? errorMessage,
  }) {
    return AddRespondentState(
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: errorMessage,
    );
  }
}

class AddRespondentController extends Notifier<AddRespondentState> {
  @override
  AddRespondentState build() => const AddRespondentState();

  Future<Respondent?> submit({
    required String fullName,
    required String nim,
    required ClassType classType,
    required String studyProgramId,
    required String concentrationId,
    required int cohortYear,
    required bool consentObtained,
  }) async {
    if (state.isSubmitting) return null;
    state = state.copyWith(isSubmitting: true, errorMessage: null);

    try {
      final repo = ref.read(respondentRepositoryProvider);
      final duplicate = await repo.existsByNim(nim);
      if (duplicate) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: 'NIM "$nim" sudah terdaftar sebagai responden.',
        );
        return null;
      }

      final created = await repo.createRespondent(
        fullName: fullName,
        nim: nim,
        classType: classType,
        studyProgramId: studyProgramId,
        concentrationId: concentrationId,
        cohortYear: cohortYear,
        consentObtained: consentObtained,
      );

      ref.invalidate(dashboardSummariesProvider);
      state = state.copyWith(isSubmitting: false);
      return created;
    } on PostgrestException catch (e) {
      final msg = e.code == '23505'
          ? 'NIM sudah terdaftar pada database.'
          : 'Gagal menyimpan data: ${e.message}';
      state = state.copyWith(isSubmitting: false, errorMessage: msg);
      return null;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Koneksi bermasalah. Data belum tersimpan.',
      );
      return null;
    }
  }
}

final addRespondentControllerProvider =
    NotifierProvider<AddRespondentController, AddRespondentState>(
  AddRespondentController.new,
);
