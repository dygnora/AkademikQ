-- ============================================================================
-- Seed Instrumen Resmi: Kuesioner Self-Assessment Akademik Mahasiswa (TIASS)
-- Jalankan di Supabase Dashboard -> SQL Editor
-- ============================================================================

DO $$
DECLARE
  v_instrument_id uuid;
BEGIN
  -- 1. Nonaktifkan instrumen lain agar hanya instrumen ini yang aktif
  UPDATE public.instruments
     SET is_active = false
   WHERE is_active = true;

  -- 2. Insert atau update instrumen TIASS v1.0
  INSERT INTO public.instruments (
    name,
    version,
    reference_title,
    reference_doi,
    scale_type,
    scale_count,
    is_active
  )
  VALUES (
    'Kuesioner Self-Assessment Akademik Mahasiswa (Adaptasi TIASS)',
    '1.0',
    'Darmayanti, K. K. H., dkk. (2024). The Indonesian Academic Self-Efficacy Scale (TIASS): Development and Psychometric Evaluation among Undergraduate Students. Jurnal Psikologi, 23(2), 154–175.',
    'https://doi.org/10.14710/jp.23.2.154-175',
    'Likert',
    4,
    true
  )
  ON CONFLICT (name, version) DO UPDATE
    SET reference_title = EXCLUDED.reference_title,
        reference_doi   = EXCLUDED.reference_doi,
        scale_type      = EXCLUDED.scale_type,
        scale_count     = EXCLUDED.scale_count,
        is_active       = true
  RETURNING id INTO v_instrument_id;

  -- 3. Insert 4 pilihan jawaban skala Likert (1 = STS s.d. 4 = SS)
  INSERT INTO public.answer_options (
    instrument_id,
    option_label,
    score_value,
    option_order
  )
  VALUES
    (v_instrument_id, 'STS (Sangat Tidak Sesuai)', 1.00, 1),
    (v_instrument_id, 'TS (Tidak Sesuai)',         2.00, 2),
    (v_instrument_id, 'S (Sesuai)',                3.00, 3),
    (v_instrument_id, 'SS (Sangat Sesuai)',        4.00, 4)
  ON CONFLICT (instrument_id, option_order) DO UPDATE
    SET option_label = EXCLUDED.option_label,
        score_value  = EXCLUDED.score_value;

  -- 4. Insert 16 butir pertanyaan (4 Dimensi, seluruhnya favorable)
  INSERT INTO public.questions (
    instrument_id,
    question_code,
    question_text,
    dimension,
    question_order,
    is_reverse_scored,
    is_active
  )
  VALUES
    -- Dimensi 1: Interaksi Lingkungan Kampus (Selaras: Interpersonal Climate)
    (
      v_instrument_id,
      'D1-01',
      'Saya merasa nyaman berkonsultasi dengan Dosen Pembimbing Akademik (PA) maupun dosen mata kuliah saat mengalami kendala studi.',
      'Interaksi Lingkungan Kampus (Interpersonal Climate)',
      1,
      false,
      true
    ),
    (
      v_instrument_id,
      'D1-02',
      'Saya mampu bekerja sama dengan baik bersama teman sekelas dalam menyelesaikan tugas kelompok.',
      'Interaksi Lingkungan Kampus (Interpersonal Climate)',
      2,
      false,
      true
    ),
    (
      v_instrument_id,
      'Saya mengetahui ke mana harus mencari bantuan atau informasi akademik di kampus ketika menghadapi masalah perkuliahan.',
      'Interaksi Lingkungan Kampus (Interpersonal Climate)',
      3,
      false,
      true
    ),
    (
      v_instrument_id,
      'Saya merasa lingkungan pertemanan di kampus mendukung semangat dan kelancaran belajar saya.',
      'Interaksi Lingkungan Kampus (Interpersonal Climate)',
      4,
      false,
      true
    ),

    -- Dimensi 2: Pengelolaan Tugas di Luar Kelas (Selaras: Self-Engagement)
    (
      v_instrument_id,
      'Saya mampu mengatur jadwal belajar mandiri sehingga tugas-tugas kuliah selesai sebelum tenggat waktu (deadline).',
      'Pengelolaan Tugas di Luar Kelas (Self-Engagement)',
      5,
      false,
      true
    ),
    (
      v_instrument_id,
      'Saya tetap berusaha memahami materi kuliah yang sulit meskipun membutuhkan waktu dan tenaga ekstra.',
      'Pengelolaan Tugas di Luar Kelas (Self-Engagement)',
      6,
      false,
      true
    ),
    (
      v_instrument_id,
      'Saya mampu menentukan cara belajar yang paling efektif bagi diri saya untuk mempersiapkan ujian atau kuis.',
      'Pengelolaan Tugas di Luar Kelas (Self-Engagement)',
      7,
      false,
      true
    ),
    (
      v_instrument_id,
      'Saya tidak mudah menyerah ketika mendapatkan nilai tugas atau ujian yang kurang memuaskan.',
      'Pengelolaan Tugas di Luar Kelas (Self-Engagement)',
      8,
      false,
      true
    ),

    -- Dimensi 3: Partisipasi di Dalam Kelas (Selaras: Problem-Solving)
    (
      v_instrument_id,
      'Saya mampu mengikuti dan memahami penjelasan materi yang disampaikan dosen selama perkuliahan berlangsung.',
      'Partisipasi di Dalam Kelas (Problem-Solving)',
      9,
      false,
      true
    ),
    (
      v_instrument_id,
      'Saya berani bertanya atau meminta penjelasan ulang kepada dosen maupun teman ketika ada materi yang belum dipahami.',
      'Partisipasi di Dalam Kelas (Problem-Solving)',
      10,
      false,
      true
    ),
    (
      v_instrument_id,
      'Saya percaya diri saat diminta mempresentasikan hasil tugas atau berdiskusi di depan kelas.',
      'Partisipasi di Dalam Kelas (Problem-Solving)',
      11,
      false,
      true
    ),
    (
      v_instrument_id,
      'Saya aktif mencatat dan menandai bagian materi penting selama perkuliahan berlangsung.',
      'Partisipasi di Dalam Kelas (Problem-Solving)',
      12,
      false,
      true
    ),

    -- Dimensi 4: Keseimbangan Kuliah & Pribadi (Kekhasan TIASS S1)
    (
      v_instrument_id,
      'Saya mampu membagi waktu dengan baik antara kegiatan kuliah dan aktivitas di luar kampus (organisasi, kerja, atau hobi).',
      'Keseimbangan Kuliah & Pribadi (TIASS S1)',
      13,
      false,
      true
    ),
    (
      v_instrument_id,
      'Urusan atau masalah pribadi tidak sampai mengganggu fokus dan kehadiran saya dalam mengikuti perkuliahan.',
      'Keseimbangan Kuliah & Pribadi (TIASS S1)',
      14,
      false,
      true
    ),
    (
      v_instrument_id,
      'Saya mampu menjaga kondisi fisik dan mental tetap stabil meskipun beban tugas kuliah sedang padat.',
      'Keseimbangan Kuliah & Pribadi (TIASS S1)',
      15,
      false,
      true
    ),
    (
      v_instrument_id,
      'Saya yakin dapat menyelesaikan studi tepat waktu sesuai rencana akademik yang telah disusun.',
      'Keseimbangan Kuliah & Pribadi (TIASS S1)',
      16,
      false,
      true
    )
  ON CONFLICT (instrument_id, question_code) DO UPDATE
    SET question_text     = EXCLUDED.question_text,
        dimension         = EXCLUDED.dimension,
        question_order    = EXCLUDED.question_order,
        is_reverse_scored = EXCLUDED.is_reverse_scored,
        is_active         = EXCLUDED.is_active;
END $$;
