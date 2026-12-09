# AkademikQ

**AkademikQ** adalah aplikasi mobile Android berbasis **Flutter** dan **Supabase (PostgreSQL)** untuk membantu peneliti/pewawancara mengumpulkan data penelitian penentuan prioritas pendampingan akademik mahasiswa melalui wawancara langsung.

> [!NOTE]
> **AkademikQ** berfokus murni sebagai aplikasi **pengumpulan data**. Pengolahan data (seperti metode **Fuzzy Tsukamoto** untuk penentuan prioritas pendampingan maupun proyek penelitian **Forward Chaining** yang terpisah) berada di luar aplikasi ini dan membaca data terstruktur dari database Supabase yang sama.

---

## Fitur Utama

1. **Autentikasi Pewawancara & Admin**
   - Login menggunakan **Supabase Auth** (tanpa registrasi publik mahasiswa).
   - Pembatasan peran (`admin` dan `interviewer`) melalui tabel `profiles` dan Row Level Security (RLS).

2. **Dashboard Statistik**
   - Menampilkan total responden, jumlah Self Assessment selesai, IPK tersimpan, serta rekap status kelengkapan absensi (`Belum Diisi`, `Sebagian`, `Lengkap`) dari view `v_respondent_research_data`.

3. **Alur Wawancara Responden**
   - **Tahap 1 — Identitas Responden**: Nama lengkap, NIM unik (teks), kelas (`Reguler`, `Malam`, `Shift`), Program Studi, Konsentrasi dinamis sesuai Prodi, Angkatan, serta persetujuan responden (`consent_obtained`).
   - **Tahap 2 — Self Assessment**: Menampilkan pertanyaan satu per layar dari instrumen aktif (`instruments`, `questions`, `answer_options`), 4 pilihan skala Likert, indikator progres, navigasi Kembali/Selanjutnya, penyimpanan draf otomatis, dan halaman **Review Jawaban**.
   - **Tahap 3 — Input IPK & Penguncian Permanen**: Validasi IPK `0.00–4.00`, lalu submit & kunci (`status = 'LOCKED'`). Setelah terkunci, trigger database mencegah perubahan/penghapusan Self Assessment dan IPK melalui aplikasi.
   - **Tahap 4 — Absensi Semester 1–4 (Opsional & Bertahap)**: Pengisian skor absensi `0–100` per mata kuliah pada Semester 1–4. Dapat dilewati, disimpan sebagian, dilengkapi kemudian, serta mendukung penambahan mata kuliah baru langsung ke **Master Mata Kuliah**. Rata-rata absensi dibedakan antara **Rata-rata Sementara** dan **Rata-rata Final** (hanya final bila seluruh Semester 1–4 berstatus `COMPLETE`).

4. **Riwayat & Detail Responden**
   - Pencarian berdasarkan **Nama** atau **NIM**.
   - Filter berdasarkan **Program Studi**, **Konsentrasi**, **Status Absensi**, dan **Angkatan**.
   - Halaman detail menampilkan identitas, status Self Assessment & IPK (read-only bila sudah terkunci), serta progres absensi Semester 1–4.

5. **Pengelolaan Master Data (Khusus Admin)**
   - **Program Studi**: Tambah, edit nama, aktif/nonaktifkan.
   - **Konsentrasi**: Tambah, edit nama, aktif/nonaktifkan per Program Studi.
   - **Master Mata Kuliah**: Dikelompokkan berdasarkan **Prodi + Konsentrasi + Angkatan + Semester (1–4)** dengan pencegahan duplikasi (`normalized_name`).
   - **Instrumen Self Assessment**: Kelola instrumen beserta versi, aktifkan instrumen, serta tambah, edit, nonaktifkan, atau hapus pertanyaan dan 4 pilihan jawaban skala Likert.

---

## Tech Stack

- **Framework**: Flutter (Dart)
- **State Management**: `flutter_riverpod`
- **Backend & Database**: `supabase_flutter` (Supabase Auth + PostgreSQL + RLS)
- **Formatting**: `intl`

---

## Struktur Proyek

```text
lib/
├── main.dart                         # Inisialisasi Supabase, tema, dan AuthGate
├── core/
│   ├── config/
│   │   └── supabase_config.dart      # Konfigurasi SUPABASE_URL & SUPABASE_ANON_KEY
│   ├── constants/
│   │   └── app_constants.dart        # Enum domain & konstanta aplikasi
│   ├── theme/
│   │   └── app_theme.dart            # Tema Material 3
│   ├── utils/
│   │   └── formatters.dart           # Normalisasi nama MK & generator kode responden
│   └── validators/
│       └── app_validators.dart       # Validasi form (email, NIM, angkatan, IPK, skor)
├── models/                           # Model data Dart sesuai skema PostgreSQL
├── services/
│   ├── supabase_service.dart         # Inisialisasi & provider SupabaseClient
│   └── auth_service.dart             # Layanan autentikasi & profil pengguna
├── repositories/
│   ├── master_repository.dart        # Akses data Prodi, Konsentrasi, dan Mata Kuliah
│   ├── respondent_repository.dart    # Akses data responden & validasi NIM
│   ├── assessment_repository.dart    # Akses data instrumen, pertanyaan, jawaban, & lock
│   └── attendance_repository.dart    # Akses data absensi & status per semester
└── features/
    ├── auth/                         # Halaman & controller login
    ├── dashboard/                    # Dashboard statistik & navigasi utama
    ├── respondents/                  # Tambah responden & detail responden
    ├── self_assessment/              # Pengisian & review Self Assessment
    ├── gpa/                          # Input IPK & submit penguncian
    ├── attendance/                   # Input absensi Semester 1–4
    ├── history/                      # Riwayat, pencarian, & filter responden
    └── master_management/            # Pengelolaan Prodi, Konsentrasi, MK, & Instrumen
```

---

## Konfigurasi & Menjalankan Aplikasi

### 1. Prasyarat
- Flutter SDK (`^3.47.x` / Dart `^3.13.x`)
- Proyek Supabase dengan skema database AkademikQ sudah diterapkan.

### 2. Setup Environment
Salin file `.env.example` menjadi `.env` di root proyek, lalu isi dengan kredensial proyek Supabase Anda (gunakan **Publishable Key** atau **Anon Public Key**, **jangan** gunakan `service_role` key):

```env
SUPABASE_URL=https://YOUR_PROJECT_ID.supabase.co
SUPABASE_ANON_KEY=YOUR_SUPABASE_PUBLISHABLE_OR_ANON_KEY
```

### 3. Install Dependensi & Jalankan
```bash
flutter pub get
flutter run --dart-define-from-file=.env
```

### 4. Build APK Android (Release)
```bash
flutter build apk --release --dart-define-from-file=.env
```

---

## Catatan Database Supabase

- **Penguncian Data**: Trigger `lock_assessment_submission_trigger` dan `validate_assessment_answer_trigger` mengunci baris `assessment_submissions` serta `assessment_answers` setelah status berubah dari `DRAFT`.
- **View Integrasi**: View `public.v_respondent_research_data` (`security_invoker = true`) menyediakan ringkasan data responden, status assessment, IPK, dan rata-rata absensi (hanya terisi bila `completed_semesters = 4`).
- **Reset Data Dummy**: Jika perlu mengosongkan data uji coba tanpa menghapus akun login (`auth.users` & `profiles`), jalankan `TRUNCATE TABLE ... RESTART IDENTITY CASCADE` di SQL Editor Supabase alih-alih `DELETE`, karena `DELETE` pada jawaban yang sudah terkunci akan ditolak oleh trigger penguncian.

---

## Pengujian & Analisis Kode

Jalankan perintah berikut untuk memastikan tidak ada masalah analisis statis maupun unit test:

```bash
flutter analyze
flutter test
```
