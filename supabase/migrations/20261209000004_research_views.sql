-- ============================================================================
-- AkademikQ: Research & Integration Views (Aplikasi Utama + Dashboard)
-- Migration: 004 - Views
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. v_respondent_research_summary
--    Structured view for Aplikasi Utama & AkademikQ History/Detail.
--    Uses security_invoker = true so RLS on underlying tables is enforced.
--    Note: final_attendance_avg is ONLY populated when all 4 semesters
--    (1..4) have status = 'COMPLETE'.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE VIEW public.v_respondent_research_summary
WITH (security_invoker = true)
AS
WITH instrument_bounds AS (
    SELECT
        instrument_id,
        MIN(score_value) AS min_score,
        MAX(score_value) AS max_score
    FROM public.answer_options
    GROUP BY instrument_id
),
assessment_scores AS (
    SELECT
        s.id AS submission_id,
        s.respondent_id,
        s.instrument_id,
        i.name AS instrument_name,
        i.version AS instrument_version,
        s.gpa,
        s.status AS assessment_status,
        s.locked_at,
        COUNT(aa.id) AS answered_count,
        SUM(
            CASE
                WHEN q.is_reverse_scored THEN (ib.max_score + ib.min_score) - ao.score_value
                ELSE ao.score_value
            END
        ) AS total_self_efficacy_score,
        ROUND(
            AVG(
                CASE
                    WHEN q.is_reverse_scored THEN (ib.max_score + ib.min_score) - ao.score_value
                    ELSE ao.score_value
                END
            ),
            2
        ) AS avg_self_efficacy_score
    FROM public.assessment_submissions s
    JOIN public.instruments i ON i.id = s.instrument_id
    LEFT JOIN instrument_bounds ib ON ib.instrument_id = s.instrument_id
    LEFT JOIN public.assessment_answers aa ON aa.submission_id = s.id
    LEFT JOIN public.questions q ON q.id = aa.question_id
    LEFT JOIN public.answer_options ao ON ao.id = aa.answer_option_id
    GROUP BY s.id, s.respondent_id, s.instrument_id, i.name, i.version, s.gpa, s.status, s.locked_at
),
semester_progress AS (
    SELECT
        respondent_id,
        COUNT(*) FILTER (WHERE status = 'COMPLETE') AS completed_semesters,
        COUNT(*) FILTER (WHERE status = 'NOT_STARTED') AS not_started_semesters,
        MAX(CASE WHEN semester = 1 THEN status END) AS sem1_status,
        MAX(CASE WHEN semester = 2 THEN status END) AS sem2_status,
        MAX(CASE WHEN semester = 3 THEN status END) AS sem3_status,
        MAX(CASE WHEN semester = 4 THEN status END) AS sem4_status
    FROM public.attendance_semester_status
    GROUP BY respondent_id
),
attendance_agg AS (
    SELECT
        respondent_id,
        COUNT(*) AS recorded_course_count,
        ROUND(AVG(attendance_score), 2) AS raw_attendance_avg
    FROM public.attendance_records
    GROUP BY respondent_id
)
SELECT
    r.id AS respondent_id,
    r.respondent_code,
    r.full_name,
    r.nim,
    r.class_type,
    r.study_program_id,
    sp.name AS study_program_name,
    r.concentration_id,
    c.name AS concentration_name,
    r.cohort_year,
    r.consent_obtained,
    r.created_at,

    -- Self Assessment & GPA
    a.instrument_id,
    a.instrument_name,
    a.instrument_version,
    COALESCE(a.assessment_status, 'NOT_STARTED') AS assessment_status,
    a.locked_at,
    COALESCE(a.answered_count, 0) AS answered_count,
    CASE
        WHEN a.assessment_status = 'LOCKED' THEN a.total_self_efficacy_score
        ELSE NULL
    END AS total_self_efficacy_score,
    CASE
        WHEN a.assessment_status = 'LOCKED' THEN a.avg_self_efficacy_score
        ELSE NULL
    END AS avg_self_efficacy_score,
    CASE
        WHEN a.assessment_status = 'LOCKED' THEN a.gpa
        ELSE NULL
    END AS gpa,

    -- Attendance completeness
    COALESCE(spg.sem1_status, 'NOT_STARTED') AS sem1_status,
    COALESCE(spg.sem2_status, 'NOT_STARTED') AS sem2_status,
    COALESCE(spg.sem3_status, 'NOT_STARTED') AS sem3_status,
    COALESCE(spg.sem4_status, 'NOT_STARTED') AS sem4_status,
    CASE
        WHEN COALESCE(spg.completed_semesters, 0) = 4 THEN 'COMPLETE'
        WHEN COALESCE(spg.not_started_semesters, 4) = 4 AND COALESCE(att.recorded_course_count, 0) = 0 THEN 'NOT_STARTED'
        ELSE 'IN_PROGRESS'
    END AS overall_attendance_status,
    COALESCE(att.recorded_course_count, 0) AS recorded_course_count,

    -- Provisional average (always visible as temporary indicator)
    att.raw_attendance_avg AS provisional_attendance_avg,

    -- Final average (ONLY populated when overall_attendance_status = 'COMPLETE')
    CASE
        WHEN COALESCE(spg.completed_semesters, 0) = 4 THEN att.raw_attendance_avg
        ELSE NULL
    END AS final_attendance_avg,

    -- Ready flag for Aplikasi Utama (Fuzzy Tsukamoto input readiness)
    (
        a.assessment_status = 'LOCKED'
        AND a.gpa IS NOT NULL
        AND COALESCE(spg.completed_semesters, 0) = 4
        AND COALESCE(att.recorded_course_count, 0) > 0
    ) AS is_research_data_complete
FROM public.respondents r
JOIN public.study_programs sp ON sp.id = r.study_program_id
JOIN public.concentrations c ON c.id = r.concentration_id
LEFT JOIN assessment_scores a ON a.respondent_id = r.id
LEFT JOIN semester_progress spg ON spg.respondent_id = r.id
LEFT JOIN attendance_agg att ON att.respondent_id = r.id;
