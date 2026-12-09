-- ============================================================================
-- AkademikQ: Row Level Security (RLS) & Access Control
-- Migration: 003 - RLS Policies
-- ============================================================================

-- Helper functions (SECURITY DEFINER to avoid RLS recursion on profiles)
CREATE OR REPLACE FUNCTION public.current_user_role()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT role FROM public.profiles WHERE id = auth.uid();
$$;

CREATE OR REPLACE FUNCTION public.is_staff()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1 FROM public.profiles
         WHERE id = auth.uid()
           AND role IN ('admin', 'interviewer')
    );
$$;

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1 FROM public.profiles
         WHERE id = auth.uid()
           AND role = 'admin'
    );
$$;

-- Enable RLS on all tables
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.study_programs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.concentrations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.respondents ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.instruments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.questions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.answer_options ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.assessment_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.assessment_answers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.courses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendance_semester_status ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.attendance_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.emergency_audit_logs ENABLE ROW LEVEL SECURITY;

-- ----------------------------------------------------------------------------
-- 1. profiles
-- ----------------------------------------------------------------------------
CREATE POLICY "Staff can read own profile or admin reads all"
    ON public.profiles FOR SELECT
    TO authenticated
    USING (id = auth.uid() OR public.is_admin());

CREATE POLICY "Admin can manage profiles"
    ON public.profiles FOR ALL
    TO authenticated
    USING (public.is_admin())
    WITH CHECK (public.is_admin());

-- ----------------------------------------------------------------------------
-- 2. study_programs & concentrations (Read: staff, Write: admin)
-- ----------------------------------------------------------------------------
CREATE POLICY "Staff can read study_programs"
    ON public.study_programs FOR SELECT
    TO authenticated
    USING (public.is_staff());

CREATE POLICY "Admin can manage study_programs"
    ON public.study_programs FOR ALL
    TO authenticated
    USING (public.is_admin())
    WITH CHECK (public.is_admin());

CREATE POLICY "Staff can read concentrations"
    ON public.concentrations FOR SELECT
    TO authenticated
    USING (public.is_staff());

CREATE POLICY "Admin can manage concentrations"
    ON public.concentrations FOR ALL
    TO authenticated
    USING (public.is_admin())
    WITH CHECK (public.is_admin());

-- ----------------------------------------------------------------------------
-- 3. instruments, questions, answer_options (Read: staff, Write: admin)
-- ----------------------------------------------------------------------------
CREATE POLICY "Staff can read instruments"
    ON public.instruments FOR SELECT
    TO authenticated
    USING (public.is_staff());

CREATE POLICY "Admin can manage instruments"
    ON public.instruments FOR ALL
    TO authenticated
    USING (public.is_admin())
    WITH CHECK (public.is_admin());

CREATE POLICY "Staff can read questions"
    ON public.questions FOR SELECT
    TO authenticated
    USING (public.is_staff());

CREATE POLICY "Admin can manage questions"
    ON public.questions FOR ALL
    TO authenticated
    USING (public.is_admin())
    WITH CHECK (public.is_admin());

CREATE POLICY "Staff can read answer_options"
    ON public.answer_options FOR SELECT
    TO authenticated
    USING (public.is_staff());

CREATE POLICY "Admin can manage answer_options"
    ON public.answer_options FOR ALL
    TO authenticated
    USING (public.is_admin())
    WITH CHECK (public.is_admin());

-- ----------------------------------------------------------------------------
-- 4. respondents (Read/Insert/Update: staff, Delete: admin only)
-- ----------------------------------------------------------------------------
CREATE POLICY "Staff can read respondents"
    ON public.respondents FOR SELECT
    TO authenticated
    USING (public.is_staff());

CREATE POLICY "Staff can insert respondents"
    ON public.respondents FOR INSERT
    TO authenticated
    WITH CHECK (public.is_staff() AND created_by = auth.uid());

CREATE POLICY "Staff can update respondents"
    ON public.respondents FOR UPDATE
    TO authenticated
    USING (public.is_staff())
    WITH CHECK (public.is_staff());

CREATE POLICY "Admin can delete respondents"
    ON public.respondents FOR DELETE
    TO authenticated
    USING (public.is_admin());

-- ----------------------------------------------------------------------------
-- 5. assessment_submissions (Locked rows cannot be updated/deleted via RLS too)
-- ----------------------------------------------------------------------------
CREATE POLICY "Staff can read assessment_submissions"
    ON public.assessment_submissions FOR SELECT
    TO authenticated
    USING (public.is_staff());

CREATE POLICY "Staff can insert draft assessment_submissions"
    ON public.assessment_submissions FOR INSERT
    TO authenticated
    WITH CHECK (public.is_staff() AND status = 'DRAFT');

CREATE POLICY "Staff can update only DRAFT assessment_submissions"
    ON public.assessment_submissions FOR UPDATE
    TO authenticated
    USING (public.is_staff() AND status = 'DRAFT')
    WITH CHECK (public.is_staff() AND status IN ('DRAFT', 'SUBMITTED', 'LOCKED'));

-- No DELETE policy for authenticated users on assessment_submissions

-- ----------------------------------------------------------------------------
-- 6. assessment_answers (Only mutable while parent submission is DRAFT)
-- ----------------------------------------------------------------------------
CREATE POLICY "Staff can read assessment_answers"
    ON public.assessment_answers FOR SELECT
    TO authenticated
    USING (public.is_staff());

CREATE POLICY "Staff can insert assessment_answers for DRAFT submission"
    ON public.assessment_answers FOR INSERT
    TO authenticated
    WITH CHECK (
        public.is_staff()
        AND EXISTS (
            SELECT 1 FROM public.assessment_submissions s
             WHERE s.id = submission_id
               AND s.status = 'DRAFT'
        )
    );

CREATE POLICY "Staff can update assessment_answers for DRAFT submission"
    ON public.assessment_answers FOR UPDATE
    TO authenticated
    USING (
        public.is_staff()
        AND EXISTS (
            SELECT 1 FROM public.assessment_submissions s
             WHERE s.id = submission_id
               AND s.status = 'DRAFT'
        )
    )
    WITH CHECK (
        public.is_staff()
        AND EXISTS (
            SELECT 1 FROM public.assessment_submissions s
             WHERE s.id = submission_id
               AND s.status = 'DRAFT'
        )
    );

CREATE POLICY "Staff can delete assessment_answers for DRAFT submission"
    ON public.assessment_answers FOR DELETE
    TO authenticated
    USING (
        public.is_staff()
        AND EXISTS (
            SELECT 1 FROM public.assessment_submissions s
             WHERE s.id = submission_id
               AND s.status = 'DRAFT'
        )
    );

-- ----------------------------------------------------------------------------
-- 7. courses (Master Mata Kuliah: staff can read/insert/update, admin deletes)
-- ----------------------------------------------------------------------------
CREATE POLICY "Staff can read courses"
    ON public.courses FOR SELECT
    TO authenticated
    USING (public.is_staff());

CREATE POLICY "Staff can insert courses"
    ON public.courses FOR INSERT
    TO authenticated
    WITH CHECK (public.is_staff());

CREATE POLICY "Staff can update courses"
    ON public.courses FOR UPDATE
    TO authenticated
    USING (public.is_staff())
    WITH CHECK (public.is_staff());

CREATE POLICY "Admin can delete courses"
    ON public.courses FOR DELETE
    TO authenticated
    USING (public.is_admin());

-- ----------------------------------------------------------------------------
-- 8. attendance_semester_status & attendance_records (Staff can manage)
-- ----------------------------------------------------------------------------
CREATE POLICY "Staff can read attendance_semester_status"
    ON public.attendance_semester_status FOR SELECT
    TO authenticated
    USING (public.is_staff());

CREATE POLICY "Staff can insert attendance_semester_status"
    ON public.attendance_semester_status FOR INSERT
    TO authenticated
    WITH CHECK (public.is_staff());

CREATE POLICY "Staff can update attendance_semester_status"
    ON public.attendance_semester_status FOR UPDATE
    TO authenticated
    USING (public.is_staff())
    WITH CHECK (public.is_staff());

CREATE POLICY "Staff can read attendance_records"
    ON public.attendance_records FOR SELECT
    TO authenticated
    USING (public.is_staff());

CREATE POLICY "Staff can insert attendance_records"
    ON public.attendance_records FOR INSERT
    TO authenticated
    WITH CHECK (public.is_staff() AND created_by = auth.uid());

CREATE POLICY "Staff can update attendance_records"
    ON public.attendance_records FOR UPDATE
    TO authenticated
    USING (public.is_staff())
    WITH CHECK (public.is_staff());

CREATE POLICY "Staff can delete attendance_records"
    ON public.attendance_records FOR DELETE
    TO authenticated
    USING (public.is_staff());

-- ----------------------------------------------------------------------------
-- 9. emergency_audit_logs (Admin read-only; written by SECURITY DEFINER triggers)
-- ----------------------------------------------------------------------------
CREATE POLICY "Admin can read emergency_audit_logs"
    ON public.emergency_audit_logs FOR SELECT
    TO authenticated
    USING (public.is_admin());
