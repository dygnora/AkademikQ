-- ============================================================================
-- AkademikQ: Triggers, Cross-Table Integrity, and Database-Level Locking
-- Migration: 002 - Triggers & Locking
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Generic updated_at trigger function
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_respondents_updated_at
    BEFORE UPDATE ON public.respondents
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_assessment_submissions_updated_at
    BEFORE UPDATE ON public.assessment_submissions
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_courses_updated_at
    BEFORE UPDATE ON public.courses
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_attendance_semester_status_updated_at
    BEFORE UPDATE ON public.attendance_semester_status
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TRIGGER trg_attendance_records_updated_at
    BEFORE UPDATE ON public.attendance_records
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ----------------------------------------------------------------------------
-- 2. Initialize attendance_semester_status (Semesters 1..4) for new respondent
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.init_respondent_attendance_statuses()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    INSERT INTO public.attendance_semester_status (respondent_id, semester, status)
    VALUES
        (NEW.id, 1, 'NOT_STARTED'),
        (NEW.id, 2, 'NOT_STARTED'),
        (NEW.id, 3, 'NOT_STARTED'),
        (NEW.id, 4, 'NOT_STARTED')
    ON CONFLICT (respondent_id, semester) DO NOTHING;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_respondents_init_attendance
    AFTER INSERT ON public.respondents
    FOR EACH ROW EXECUTE FUNCTION public.init_respondent_attendance_statuses();

-- ----------------------------------------------------------------------------
-- 3. Helper: Check if emergency DB override is active (only postgres/service_role)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.is_emergency_override()
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_role TEXT := current_setting('request.jwt.claim.role', true);
    v_override TEXT := current_setting('app.emergency_override', true);
BEGIN
    -- Only direct postgres/supabase_admin session or service_role with explicit override
    IF (current_user IN ('postgres', 'supabase_admin') OR v_role = 'service_role')
       AND v_override = 'true' THEN
        RETURN true;
    END IF;
    RETURN false;
END;
$$;

-- ----------------------------------------------------------------------------
-- 4. Assessment Submission Validation & Hard Locking
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enforce_assessment_submission_lock()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_total_active_questions INTEGER;
    v_total_answered INTEGER;
BEGIN
    -- Handle DELETE
    IF TG_OP = 'DELETE' THEN
        IF OLD.status IN ('SUBMITTED', 'LOCKED') THEN
            IF public.is_emergency_override() THEN
                INSERT INTO public.emergency_audit_logs (table_name, record_id, action, reason, old_data)
                VALUES (
                    'assessment_submissions',
                    OLD.id,
                    'DELETE',
                    coalesce(current_setting('app.emergency_reason', true), 'Emergency admin delete'),
                    to_jsonb(OLD)
                );
                RETURN OLD;
            END IF;
            RAISE EXCEPTION 'Data assessment yang sudah dikunci tidak dapat dihapus melalui aplikasi.';
        END IF;
        RETURN OLD;
    END IF;

    -- Handle UPDATE
    IF TG_OP = 'UPDATE' THEN
        -- Prevent any modification once SUBMITTED or LOCKED
        IF OLD.status IN ('SUBMITTED', 'LOCKED') THEN
            IF public.is_emergency_override() THEN
                INSERT INTO public.emergency_audit_logs (table_name, record_id, action, reason, old_data, new_data)
                VALUES (
                    'assessment_submissions',
                    OLD.id,
                    'UPDATE',
                    coalesce(current_setting('app.emergency_reason', true), 'Emergency admin update'),
                    to_jsonb(OLD),
                    to_jsonb(NEW)
                );
                RETURN NEW;
            END IF;
            RAISE EXCEPTION 'Self Assessment dan IPK sudah dikunci dan tidak dapat diubah melalui aplikasi.';
        END IF;

        -- Prevent changing respondent_id or instrument_id after creation if answers exist
        IF NEW.respondent_id <> OLD.respondent_id THEN
            RAISE EXCEPTION 'respondent_id tidak dapat diubah.';
        END IF;

        -- Transitioning from DRAFT -> SUBMITTED or LOCKED
        IF OLD.status = 'DRAFT' AND NEW.status IN ('SUBMITTED', 'LOCKED') THEN
            -- 1. GPA must be present
            IF NEW.gpa IS NULL THEN
                RAISE EXCEPTION 'IPK wajib diisi sebelum submit dan penguncian.';
            END IF;

            -- 2. Instrument must have active questions and all must be answered
            SELECT count(*)
              INTO v_total_active_questions
              FROM public.questions q
             WHERE q.instrument_id = NEW.instrument_id
               AND q.is_active = true;

            IF v_total_active_questions = 0 THEN
                RAISE EXCEPTION 'Instrumen belum memiliki pertanyaan aktif.';
            END IF;

            SELECT count(*)
              INTO v_total_answered
              FROM public.assessment_answers aa
              JOIN public.questions q ON q.id = aa.question_id
             WHERE aa.submission_id = NEW.id
               AND q.instrument_id = NEW.instrument_id
               AND q.is_active = true;

            IF v_total_answered < v_total_active_questions THEN
                RAISE EXCEPTION 'Seluruh pertanyaan Self Assessment (% dari %) wajib dijawab sebelum submit.',
                    v_total_answered, v_total_active_questions;
            END IF;

            -- Force status to LOCKED and stamp lock metadata
            NEW.status := 'LOCKED';
            NEW.locked_at := now();
            NEW.submitted_by := coalesce(NEW.submitted_by, auth.uid());
        END IF;

        RETURN NEW;
    END IF;

    -- Handle INSERT (must start as DRAFT unless emergency override)
    IF TG_OP = 'INSERT' THEN
        IF NEW.status <> 'DRAFT' AND NOT public.is_emergency_override() THEN
            RAISE EXCEPTION 'Submission baru harus dimulai dengan status DRAFT.';
        END IF;
        RETURN NEW;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_assessment_submissions_lock
    BEFORE INSERT OR UPDATE OR DELETE ON public.assessment_submissions
    FOR EACH ROW EXECUTE FUNCTION public.enforce_assessment_submission_lock();

-- ----------------------------------------------------------------------------
-- 5. Assessment Answers Validation & Hard Locking
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.enforce_assessment_answer_integrity_and_lock()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_submission_status TEXT;
    v_submission_instrument UUID;
    v_question_instrument UUID;
    v_question_active BOOLEAN;
    v_option_instrument UUID;
    v_target_submission_id UUID;
BEGIN
    v_target_submission_id := CASE WHEN TG_OP = 'DELETE' THEN OLD.submission_id ELSE NEW.submission_id END;

    SELECT s.status, s.instrument_id
      INTO v_submission_status, v_submission_instrument
      FROM public.assessment_submissions s
     WHERE s.id = v_target_submission_id;

    IF v_submission_status IS NULL THEN
        RAISE EXCEPTION 'Submission tidak ditemukan.';
    END IF;

    -- Block any mutation when submission is SUBMITTED or LOCKED
    IF v_submission_status IN ('SUBMITTED', 'LOCKED') THEN
        IF public.is_emergency_override() THEN
            INSERT INTO public.emergency_audit_logs (table_name, record_id, action, reason, old_data, new_data)
            VALUES (
                'assessment_answers',
                coalesce(OLD.id, NEW.id),
                CASE WHEN TG_OP = 'DELETE' THEN 'DELETE' ELSE 'UPDATE' END,
                coalesce(current_setting('app.emergency_reason', true), 'Emergency admin answer change'),
                CASE WHEN TG_OP IN ('UPDATE', 'DELETE') THEN to_jsonb(OLD) ELSE NULL END,
                CASE WHEN TG_OP IN ('INSERT', 'UPDATE') THEN to_jsonb(NEW) ELSE NULL END
            );
            IF TG_OP = 'DELETE' THEN
                RETURN OLD;
            END IF;
        ELSE
            RAISE EXCEPTION 'Jawaban Self Assessment sudah dikunci dan tidak dapat diubah atau dihapus.';
        END IF;
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    -- Validate question belongs to the submission's instrument and is active
    SELECT q.instrument_id, q.is_active
      INTO v_question_instrument, v_question_active
      FROM public.questions q
     WHERE q.id = NEW.question_id;

    IF v_question_instrument IS DISTINCT FROM v_submission_instrument THEN
        RAISE EXCEPTION 'Pertanyaan tidak sesuai dengan instrumen pada submission ini.';
    END IF;

    IF v_question_active IS NOT TRUE THEN
        RAISE EXCEPTION 'Pertanyaan tidak aktif.';
    END IF;

    -- Validate answer_option belongs to the submission's instrument
    SELECT ao.instrument_id
      INTO v_option_instrument
      FROM public.answer_options ao
     WHERE ao.id = NEW.answer_option_id;

    IF v_option_instrument IS DISTINCT FROM v_submission_instrument THEN
        RAISE EXCEPTION 'Pilihan jawaban tidak sesuai dengan instrumen pada submission ini.';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_assessment_answers_lock
    BEFORE INSERT OR UPDATE OR DELETE ON public.assessment_answers
    FOR EACH ROW EXECUTE FUNCTION public.enforce_assessment_answer_integrity_and_lock();

-- ----------------------------------------------------------------------------
-- 6. Attendance Records Integrity & Semester Status Sync
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.validate_attendance_record_course()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_resp RECORD;
    v_course RECORD;
BEGIN
    SELECT study_program_id, concentration_id, cohort_year
      INTO v_resp
      FROM public.respondents
     WHERE id = NEW.respondent_id;

    SELECT study_program_id, concentration_id, cohort_year, semester
      INTO v_course
      FROM public.courses
     WHERE id = NEW.course_id;

    IF v_resp IS NULL OR v_course IS NULL THEN
        RAISE EXCEPTION 'Responden atau mata kuliah tidak ditemukan.';
    END IF;

    IF v_resp.study_program_id <> v_course.study_program_id
       OR v_resp.concentration_id <> v_course.concentration_id
       OR v_resp.cohort_year <> v_course.cohort_year THEN
        RAISE EXCEPTION 'Mata kuliah tidak sesuai dengan program studi, konsentrasi, atau angkatan responden.';
    END IF;

    -- Automatically move semester status from NOT_STARTED -> IN_PROGRESS
    UPDATE public.attendance_semester_status
       SET status = 'IN_PROGRESS',
           completed_at = NULL
     WHERE respondent_id = NEW.respondent_id
       AND semester = v_course.semester
       AND status = 'NOT_STARTED';

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_attendance_records_validate
    BEFORE INSERT OR UPDATE ON public.attendance_records
    FOR EACH ROW EXECUTE FUNCTION public.validate_attendance_record_course();

-- ----------------------------------------------------------------------------
-- 7. Attendance Semester Status completed_at timestamp management
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.manage_attendance_semester_completed_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.status = 'COMPLETE' AND (OLD.status IS DISTINCT FROM 'COMPLETE') THEN
        NEW.completed_at := coalesce(NEW.completed_at, now());
    ELSIF NEW.status <> 'COMPLETE' THEN
        NEW.completed_at := NULL;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_attendance_semester_completed_at
    BEFORE INSERT OR UPDATE ON public.attendance_semester_status
    FOR EACH ROW EXECUTE FUNCTION public.manage_attendance_semester_completed_at();
