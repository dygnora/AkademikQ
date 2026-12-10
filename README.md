# AkademikQ

**AkademikQ** adalah aplikasi mobile Android berbasis **Flutter** dan **Supabase (PostgreSQL)** untuk membantu peneliti/pewawancara mengumpulkan data penelitian penentuan prioritas pendampingan akademik mahasiswa melalui wawancara langsung.

> [!NOTE]
> **AkademikQ** berfokus murni sebagai aplikasi **pengumpulan data**. Pengolahan data (seperti metode **Fuzzy Tsukamoto** untuk penentuan prioritas pendampingan maupun proyek penelitian **Forward Chaining** yang terpisah) berada di luar aplikasi ini dan membaca data terstruktur dari database Supabase yang sama.

---

## Fitur Utama

1. **Autentikasi Staf & Sinkronisasi Multi-Admin**
   - Login menggunakan **Supabase Auth** (tanpa registrasi publik mahasiswa) pada halaman Login bertema **Amber** dengan animasi ikon akademik mengambang.
   - Pembatasan peran (`admin` dan `interviewer`) melalui tabel `profiles` dan Row Level Security (RLS).
   - Tombol **Muat Ulang (Refresh)** tersedia di **Dashboard**, **Riwayat Responden**, **Pengelolaan Master Data**, dan **Absensi** untuk menyinkronkan perubahan data antar-admin secara langsung.

2. **Dashboard Statistik & Tema Day/Night**
   - Header AppBar bergaya logo **AkademikQ**.
   - Grid statistik responsif (2 kolom di ponsel, 3 kolom di layar lebar/tablet) dari view `v_respondent_research_data`.
   - Dukungan **Mode Terang (Day) & Mode Gelap (Night)** bertema **Amber** yang tersimpan otomatis di perangkat (`shared_preferences`), dapat diubah dari halaman Login maupun Dashboard.

3. **Alur Wawancara & Pengumpulan Data Responden**
   - **Tahap 1 — Identitas Responden (Tambah & Edit)**:
     - Input Nama lengkap, NIM unik (teks), kelas (`Reguler`, `Malam`, `Shift`), Program Studi, Konsentrasi dinamis sesuai Prodi, Angkatan, dan persetujuan responden (`consent_obtained`).
     - Fitur **Edit Identitas Responden** di halaman Detail Responden untuk memperbaiki typo Nama/NIM/Kelas. Program Studi, Konsentrasi, dan Angkatan tetap dapat diubah selama responden belum memiliki data absensi (dikunci otomatis bila absensi sudah ada untuk menjaga integritas relasi mata kuliah).
   - **Tahap 2 — Self Assessment**:
     - Mendukung instrumen dinamis termasuk seed resmi **Adaptasi TIASS v1.0** (`supabase/seed_tiass_instrument.sql`: 16 butir pertanyaan, 4 dimensi, skala Likert 1–4 `STS–SS`).
     - Tampilan 1 pertanyaan per layar dengan transisi animasi, badge dimensi penuh, penyimpanan draf otomatis, dan halaman **Review Jawaban**.
     - Jawaban pada halaman Review & Lihat Jawaban Terkunci ditampilkan dengan **badge warna semantik** (`STS` Merah, `TS` Oranye, `S` Biru, `SS` Hijau).
   - **Tahap 3 — Input IPK & Penguncian Permanen**:
     - Validasi IPK `0.00–4.00`, lalu submit & kunci (`status = 'LOCKED'`). Setelah terkunci, trigger database mencegah perubahan/penghapusan Self Assessment dan IPK melalui aplikasi.
   - **Tahap 4 — Absensi Semester 1–4 (Opsional & Bertahap)**:
     - Pengisian skor absensi `0–100` per mata kuliah pada Semester 1–4. Dapat dilewati, disimpan sebagian, dilengkapi kemudian, serta mendukung penambahan mata kuliah baru langsung ke **Master Mata Kuliah**.
     - Validasi ketat: semester hanya dapat ditandai **Lengkap (`COMPLETE`)** apabila seluruh mata kuliah pada semester tersebut sudah terisi skornya, dan otomatis kembali ke **Sebagian (`IN_PROGRESS`)** bila ada mata kuliah baru ditambahkan.
     - Pemisahan **Rata-rata Sementara** dan **Rata-rata Final** (hanya final bila seluruh Semester 1–4 berstatus `COMPLETE`).

4. **Riwayat, Filter, & Detail Responden**
   - Pencarian berdasarkan **Nama** atau **NIM**.
   - Filter berdasarkan **Program Studi**, **Konsentrasi**, **Status Absensi**, dan **Angkatan**, lengkap dengan tombol **Reset** filter cepat.
   - Halaman **Detail Responden** melakukan *auto-refresh* otomatis setelah kembali dari pengisian Self Assessment, Edit Identitas, atau Absensi.

5. **Export Data Penelitian (PDF & CSV)**
   - **Export PDF Per Mahasiswa** (dari Detail Responden): Laporan detail berisi identitas responden, ringkasan akademik (IPK, total skor mentah, indeks `0–100`, rata-rata absensi), tabel rincian seluruh pertanyaan & jawaban Self Assessment, serta status dan tabel skor absensi Semester 1–4.
   - **Export CSV Semua Mahasiswa** (dari Riwayat Responden): Rekap dataset berformat UTF-8 BOM siap olah di Excel/SPSS/Fuzzy Tsukamoto, mengikuti filter yang sedang aktif.

6. **Pengelolaan Master Data (Khusus Admin)**
   - **Program Studi**: Tambah, edit nama, aktif/nonaktifkan.
   - **Konsentrasi**: Tambah, edit nama, aktif/nonaktifkan per Program Studi.
   - **Master Mata Kuliah**: Dikelompokkan berdasarkan **Prodi + Konsentrasi + Angkatan + Semester (1–4)** dengan pencegahan duplikasi (`normalized_name`).
   - **Instrumen Self Assessment**: Tambah, edit, aktif/nonaktifkan, dan hapus instrumen, pilihan jawaban skala Likert, serta pertanyaan (dengan proteksi data historis bila sudah pernah dijawab responden).

---

## Tech Stack

- **Framework**: Flutter (Dart)
- **State Management**: `flutter_riverpod`
- **Backend & Database**: `supabase_flutter` (Supabase Auth + PostgreSQL + RLS)
- **Export & Share**: `pdf`, `share_plus`, `path_provider`
- **Local Preferences & Formatting**: `shared_preferences`, `intl`
- **Launcher Icon**: `flutter_launcher_icons` (`assets/icon/app_icon.png`)

---

## Struktur Proyek

```text
assets/
└── icon/
    └── app_icon.png                  # Ikon aplikasi Android
supabase/
├── README.md                         # Catatan referensi skema database live
└── seed_tiass_instrument.sql         # Seed instrumen resmi Adaptasi TIASS v1.0 (16 butir)
lib/
├── main.dart                         # Inisialisasi Supabase, tema Day/Night, & AuthGate
├── core/
│   ├── config/
│   │   └── supabase_config.dart      # Konfigurasi SUPABASE_URL & SUPABASE_ANON_KEY
│   ├── constants/
│   │   └── app_constants.dart        # Enum domain & konstanta aplikasi
│   ├── theme/
│   │   ├── app_theme.dart            # Tema Amber Material 3 (Light & Dark)
│   │   └── theme_provider.dart       # State & persistensi Mode Terang/Gelap
│   ├── utils/
│   │   └── formatters.dart           # Normalisasi nama MK & generator kode responden
│   └── validators/
│       └── app_validators.dart       # Validasi form (email, NIM, angkatan, IPK, skor)
├── models/                           # Model data Dart sesuai skema PostgreSQL
├── services/
│   ├── supabase_service.dart         # Inisialisasi & provider SupabaseClient
│   ├── auth_service.dart             # Layanan autentikasi & profil pengguna
│   └── export_service.dart           # Generator PDF detail & CSV rekap responden
├── repositories/
│   ├── master_repository.dart        # Akses data Prodi, Konsentrasi, dan Mata Kuliah
│   ├── respondent_repository.dart    # Akses data responden, update, & validasi NIM
│   ├── assessment_repository.dart    # Akses instrumen, pertanyaan, jawaban, & lock
│   └── attendance_repository.dart    # Akses data absensi & status per semester
├── shared/
│   └── widgets/                      # Komponen UI reusable (StatusBadge, EmptyStateView)
└── features/
    ├── auth/                         # Halaman login animasi & controller
    ├── dashboard/                    # Dashboard statistik responsif & header logo
    ├── respondents/                  # Tambah, edit, dan detail responden
    ├── self_assessment/              # Pengisian, review, & tampilan terkunci berwarna
    ├── gpa/                          # Input IPK & submit penguncian
    ├── attendance/                   # Input absensi Semester 1–4 + validasi kelengkapan
    ├── history/                      # Riwayat, pencarian, filter, & export CSV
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
Output APK berada di `build/app/outputs/flutter-apk/app-release.apk`.

*(Jika mengganti gambar di `assets/icon/app_icon.png`, jalankan `dart run flutter_launcher_icons` sebelum build APK).*

---

## Catatan Database Supabase

- **Seed Instrumen Resmi**: Jalankan [seed_tiass_instrument.sql](file:///c:/Users/DD/Documents/Projects/AplikasiMobile/akademikq/supabase/seed_tiass_instrument.sql) di Supabase SQL Editor untuk mengisi instrumen Adaptasi TIASS v1.0 (16 pertanyaan, 4 dimensi, skala 1–4 `STS–SS`).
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
