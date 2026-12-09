-- ============================================================================
-- AkademikQ: Initial Database Schema (PostgreSQL / Supabase)
-- Migration: 001 - Core Tables, Constraints, and Indexes
-- ============================================================================

-- Enable pgcrypto for gen_random_uuid() if not already enabled
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ----------------------------------------------------------------------------
-- 1. profiles (Authenticated app users: admin / interviewer)
-- ----------------------------------------------------------------------------
CREATE TABLE public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT NOT NULL,
    role TEXT NOT NULL CHECK (role IN ('admin', 'interviewer')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- 2. study_programs (Master Program Studi)
-- ----------------------------------------------------------------------------
CREATE TABLE public.study_programs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL UNIQUE,
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- 3. concentrations (Master Konsentrasi)
-- ----------------------------------------------------------------------------
CREATE TABLE public.concentrations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    study_program_id UUID NOT NULL REFERENCES public.study_programs(id) ON DELETE RESTRICT,
    name TEXT NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (study_program_id, name),
    -- Composite unique key to enforce study_program_id consistency in child tables
    UNIQUE (id, study_program_id)
);

-- ----------------------------------------------------------------------------
-- 4. respondents (Identitas Responden / Mahasiswa)
-- ----------------------------------------------------------------------------
CREATE SEQUENCE IF NOT EXISTS public.respondent_code_seq START 1;

CREATE TABLE public.respondents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    respondent_code TEXT NOT NULL UNIQUE DEFAULT (
        'RSP-' || to_char(now(), 'YYYY') || '-' || lpad(nextval('public.respondent_code_seq')::TEXT, 4, '0')
    ),
    full_name TEXT NOT NULL CHECK (char_length(trim(full_name)) > 0),
    nim TEXT NOT NULL UNIQUE CHECK (char_length(trim(nim)) > 0),
    class_type TEXT NOT NULL CHECK (class_type IN ('Reguler', 'Malam', 'Shift')),
    study_program_id UUID NOT NULL REFERENCES public.study_programs(id) ON DELETE RESTRICT,
    concentration_id UUID NOT NULL REFERENCES public.concentrations(id) ON DELETE RESTRICT,
    cohort_year SMALLINT NOT NULL CHECK (cohort_year BETWEEN 2000 AND 2100),
    consent_obtained BOOLEAN NOT NULL DEFAULT false,
    created_by UUID NOT NULL DEFAULT auth.uid() REFERENCES public.profiles(id) ON DELETE RESTRICT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT fk_respondents_concentration_program
        FOREIGN KEY (concentration_id, study_program_id)
        REFERENCES public.concentrations(id, study_program_id)
        ON DELETE RESTRICT
);

CREATE INDEX idx_respondents_study_program ON public.respondents(study_program_id);
CREATE INDEX idx_respondents_concentration ON public.respondents(concentration_id);
CREATE INDEX idx_respondents_cohort_year ON public.respondents(cohort_year);
CREATE INDEX idx_respondents_created_by ON public.respondents(created_by);

-- ----------------------------------------------------------------------------
-- 5. instruments (Instrumen Self Assessment & Versi)
-- ----------------------------------------------------------------------------
CREATE TABLE public.instruments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    version TEXT NOT NULL,
    reference_title TEXT,
    reference_doi TEXT,
    scale_type TEXT NOT NULL DEFAULT 'LIKERT_4',
    scale_count INTEGER NOT NULL DEFAULT 4 CHECK (scale_count = 4),
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (name, version)
);

-- ----------------------------------------------------------------------------
-- 6. questions (Pertanyaan Self Assessment)
-- ----------------------------------------------------------------------------
CREATE TABLE public.questions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    instrument_id UUID NOT NULL REFERENCES public.instruments(id) ON DELETE RESTRICT,
    question_code TEXT NOT NULL,
    question_text TEXT NOT NULL,
    dimension TEXT,
    question_order INTEGER NOT NULL CHECK (question_order > 0),
    is_reverse_scored BOOLEAN NOT NULL DEFAULT false,
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (instrument_id, question_code),
    UNIQUE (instrument_id, question_order)
);

CREATE INDEX idx_questions_instrument ON public.questions(instrument_id, question_order);

-- ----------------------------------------------------------------------------
-- 7. answer_options (Pilihan Jawaban Skala Likert 4)
-- ----------------------------------------------------------------------------
CREATE TABLE public.answer_options (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    instrument_id UUID NOT NULL REFERENCES public.instruments(id) ON DELETE RESTRICT,
    option_label TEXT NOT NULL,
    score_value INTEGER NOT NULL,
    option_order INTEGER NOT NULL CHECK (option_order BETWEEN 1 AND 4),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (instrument_id, option_order),
    UNIQUE (instrument_id, option_label)
);

CREATE INDEX idx_answer_options_instrument ON public.answer_options(instrument_id, option_order);

-- ----------------------------------------------------------------------------
-- 8. assessment_submissions (Sesi Pengisian Self Assessment & IPK)
-- ----------------------------------------------------------------------------
CREATE TABLE public.assessment_submissions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    respondent_id UUID NOT NULL UNIQUE REFERENCES public.respondents(id) ON DELETE RESTRICT,
    instrument_id UUID NOT NULL REFERENCES public.instruments(id) ON DELETE RESTRICT,
    gpa NUMERIC(3,2) CHECK (gpa IS NULL OR (gpa >= 0.00 AND gpa <= 4.00)),
    status TEXT NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT', 'SUBMITTED', 'LOCKED')),
    locked_at TIMESTAMPTZ,
    submitted_by UUID REFERENCES public.profiles(id) ON DELETE RESTRICT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_assessment_submissions_status ON public.assessment_submissions(status);

-- ----------------------------------------------------------------------------
-- 9. assessment_answers (Jawaban Pertanyaan per Submission)
-- ----------------------------------------------------------------------------
CREATE TABLE public.assessment_answers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    submission_id UUID NOT NULL REFERENCES public.assessment_submissions(id) ON DELETE CASCADE,
    question_id UUID NOT NULL REFERENCES public.questions(id) ON DELETE RESTRICT,
    answer_option_id UUID NOT NULL REFERENCES public.answer_options(id) ON DELETE RESTRICT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (submission_id, question_id)
);

CREATE INDEX idx_assessment_answers_submission ON public.assessment_answers(submission_id);

-- ----------------------------------------------------------------------------
-- 10. courses (Master Mata Kuliah)
-- ----------------------------------------------------------------------------
CREATE TABLE public.courses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    study_program_id UUID NOT NULL REFERENCES public.study_programs(id) ON DELETE RESTRICT,
    concentration_id UUID NOT NULL REFERENCES public.concentrations(id) ON DELETE RESTRICT,
    cohort_year SMALLINT NOT NULL CHECK (cohort_year BETWEEN 2000 AND 2100),
    semester SMALLINT NOT NULL CHECK (semester BETWEEN 1 AND 4),
    course_name TEXT NOT NULL CHECK (char_length(trim(course_name)) > 0),
    normalized_name TEXT NOT NULL GENERATED ALWAYS AS (
        lower(regexp_replace(trim(course_name), '\s+', ' ', 'g'))
    ) STORED,
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT fk_courses_concentration_program
        FOREIGN KEY (concentration_id, study_program_id)
        REFERENCES public.concentrations(id, study_program_id)
        ON DELETE RESTRICT,
    UNIQUE (study_program_id, concentration_id, cohort_year, semester, normalized_name)
);

CREATE INDEX idx_courses_lookup
    ON public.courses(study_program_id, concentration_id, cohort_year, semester, is_active);

-- ----------------------------------------------------------------------------
-- 11. attendance_semester_status (Status Kelengkapan Absensi Semester 1-4)
-- ----------------------------------------------------------------------------
CREATE TABLE public.attendance_semester_status (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    respondent_id UUID NOT NULL REFERENCES public.respondents(id) ON DELETE CASCADE,
    semester SMALLINT NOT NULL CHECK (semester BETWEEN 1 AND 4),
    status TEXT NOT NULL DEFAULT 'NOT_STARTED' CHECK (status IN ('NOT_STARTED', 'IN_PROGRESS', 'COMPLETE')),
    completed_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (respondent_id, semester)
);

CREATE INDEX idx_attendance_semester_status_resp
    ON public.attendance_semester_status(respondent_id, semester);

-- ----------------------------------------------------------------------------
-- 12. attendance_records (Skor Absensi per Mata Kuliah per Responden)
-- ----------------------------------------------------------------------------
CREATE TABLE public.attendance_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    respondent_id UUID NOT NULL REFERENCES public.respondents(id) ON DELETE CASCADE,
    course_id UUID NOT NULL REFERENCES public.courses(id) ON DELETE RESTRICT,
    attendance_score NUMERIC(5,2) NOT NULL CHECK (attendance_score >= 0 AND attendance_score <= 100),
    created_by UUID NOT NULL DEFAULT auth.uid() REFERENCES public.profiles(id) ON DELETE RESTRICT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (respondent_id, course_id)
);

CREATE INDEX idx_attendance_records_resp ON public.attendance_records(respondent_id);
CREATE INDEX idx_attendance_records_course ON public.attendance_records(course_id);

-- ----------------------------------------------------------------------------
-- 13. emergency_audit_logs (Jejak Audit Koreksi Darurat oleh Administrator DB)
-- ----------------------------------------------------------------------------
CREATE TABLE public.emergency_audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    table_name TEXT NOT NULL,
    record_id UUID NOT NULL,
    action TEXT NOT NULL CHECK (action IN ('UPDATE', 'DELETE')),
    reason TEXT NOT NULL,
    old_data JSONB,
    new_data JSONB,
    performed_by TEXT NOT NULL DEFAULT current_user,
    performed_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
