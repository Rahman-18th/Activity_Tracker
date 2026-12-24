# Product Requirements Document (PRD)
**Project:** Activity Tracker (Code Name: **Momentum**)
**Version:** 1.0 (MVP) → Scalable Roadmap
**Date:** 2024-12-23
**Status:** Draft untuk Review

---

## 1. Executive Summary
**Momentum** adalah aplikasi pelacak aktivitas harian yang tidak hanya mencatat "apa & kapan", tapi memahami **"bagaimana energi kamu"** untuk menjadwalkan ulang tugas secara otomatis agar pengguna selalu bekerja di *peak performance* mereka.

**Visi:** Menjadi "Kalender Cerdas Pribadi" yang mengoptimalkan produktivitas berbasis ritme biologis (Chronotype) & AI, bukan sekadar *to-do list*.

**Target MVP:** Single-user, Offline-first, Local-only, Android/iOS/Web/Desktop.

---

## 2. Problem Statement
1.  **Static Scheduling:** Kalender & To-do list tradisional memperlakukan semua jam sama (9 pagi = 9 malam), padahal energi kognitif fluktuatif.
2.  **Procrastination Loop:** Tugas besar menakutkan → ditunda → *guilt* → energi turun → semakin ditunda.
3.  **Context Switching Cost:** Pengguna manual pindah-pindah app (Kalender + Timer + Note + AI Chat) → *cognitive load* tinggi.
4.  **Data Silo & Lock-in:** Data terkunci di vendor cloud, sulit diekspor/migrasi, privasi ragu.

---

## 3. User Personas
| Persona | Karakteristik | Pain Point Utama |
| :--- | :--- | :--- |
| **Professional Maker** (Dev, Writer, Designer) | Butuh *deep work* blocks, kontrol jadwal penuh. | Meeting fragmentasi hari, sulit jaga *flow state*. |
| **Student / Learner** | Banyak tugas kecil, deadline dekat, energi naik turun. | *Cramming*, lupa review, *burnout* sebelum ujian. |
| **Freelancer / Solo Founder** | Serba bisa (Ops, Sales, Produk), konteks ganti terus. | Overwhelm, prioritas kabur, *revenue-generating activity* tersisih. |

---

## 4. Core Value Proposition (USP)
1.  **Energy-Aware Scheduling:** AI mempelajari kurva energi harian user → otomatis taruh *Deep Work* di *Peak Energy*, *Admin/Shallow* di *Low Energy*.
2.  **Micro-Commitment Engine:** Tombol **"Mulai 2 Menit"** memecah tugas besar jadi *micro-step* non-threatening.
3.  **Unified Focus Terminal:** Satu layar: Timer (Pomodoro/Countdown) + Task Detail + Notes + AI Assistant (Breakdown/Refactor) → *Zero Context Switch*.
4.  **Local-First & Portable:** SQLite (Drift) di device → Sync optional ke Supabase (PostgreSQL) → Export SQL/JSON/CSV kapan saja.

---

## 5. Functional Requirements (MVP - Phase 1)

### 5.1 Activity Management (CRUD+)
| ID | Fitur | Detail & Validasi | Priority |
| :--- | :--- | :--- | :--- |
| **A-01** | **Tambah Aktivitas** | Modal Bottom Sheet: Nama (required, max 100 char), Durasi (required, int > 0, menit), Kategori (Tag/Color), Catatan (Optional). | P0 |
| **A-02** | **Daftar Aktivitas** | List kartu: Drag-to-reorder (priority), Swipe actions (Selesai/Hapus/Edit), Group by Date/Status. | P0 |
| **A-03** | **Status Siklus** | `Planned` → `In Progress` (Timer start) → `Done` / `Paused` / `Cancelled`. | P0 |
| **A-04** | **Timer Terintegrasi** | Tap "Mulai" → Countdown/Count-up modal (Fullscreen/PIP). Finish → Auto-log actual duration. | P1 |
| **A-05** | **Kategori & Tag** | Pre-defined (Deep Work, Shallow, Health, Learning, Personal) + Custom. Color-coded. | P1 |

### 5.2 Local Persistence & Settings
| ID | Fitur | Detail |
| :--- | :--- | :--- |
| **S-01** | **Offline-First DB** | Drift (SQLite). Schema: `activities`, `categories`, `settings`, `sync_queue`. |
| **S-02** | **Settings** | Tema (Light/Dark/System), Jam Kerja Default, Notifikasi Default, Bahasa. |
| **S-03** | **Backup/Export** | Export DB ke file `.sql` / `.json` ke *Downloads* / *Files App*. |

---

## 6. Non-Functional Requirements (NFR)

| Kategori | Spesifikasi |
| :--- | :--- |
| **Performance** | Cold start < 1.5s (Low-end Android API 24+). 60fps scroll 10k items (ListView.builder + Keys). |
| **Reliability** | Crash-free rate > 99.5%. Data integrity: ACID SQLite, Optimistic UI + Rollback on error. |
| **Security** | **No Analytics/Tracking default.** Biometric Lock (Optional). Encrypted SharedPrefs untuk API Keys (nanti). RLS di Supabase (Phase 2). |
| **Accessibility** | Semantic labels, Kontras WCAG AA, Dynamic Font Size support, TalkBack/VoiceOver tested. |
| **Platform** | Android (minSdk 24), iOS (13+), Web (PWA), Windows 10+, macOS 11+, Linux (AppImage/Snap). |
| **Architecture** | Clean Architecture + Feature-First. Pure Dart Domain. Test Coverage > 80% Domain/Data. |

---

## 7. Technical Stack (Locked)
| Layer | Technology | Version Constraint |
| :--- | :--- | :--- |
| **UI Framework** | Flutter | `^3.24` (Dart `^3.5`) |
| **State Mgmt** | Riverpod (Generator) | `^2.5` |
| **Routing** | GoRouter | `^14.0` |
| **Local DB** | Drift (flutter_drift + sqlite3_flutter_libs) | `^2.18` |
| **Serialization** | Freezed + Json Serializable | `^2.5` / `^6.8` |
| **Networking** | Dio + Retrofit | `^5.4` / `^4.1` |
| **Backend (Ph2+)** | Supabase (PostgreSQL + Auth + Realtime + Edge Functions) | `^2.3` |
| **DI** | Riverpod (Built-in) | - |
| **Testing** | flutter_test, Mocktail, Patrol | Latest |
| **Code Gen** | build_runner, Melos (Monorepo ready) | Latest |
| **CI/CD** | GitHub Actions + Fastlane | - |
| **Lint/Format** | flutter_lints (Strict), dart_code_metrics | - |

---

## 8. Roadmap & Phases

### Phase 1: **Foundation & Core Loop** (Current - 2-3 Minggu)
- [x] Project Setup & CI/CD Pipeline (GitHub Actions: Analyze, Test, Build APK/AAB/IPA/Web).
- [x] Clean Arch Structure + Theme System + GoRouter Shell.
- [ ] **Drift DB Setup** (Schema, DAO, Repository Impl).
- [ ] **Activity CRUD UI** (List, Form Modal, Swipe Actions, Reorder).
- [ ] **Integrated Timer** (Foreground Service / Isolate untuk background accuracy).
- [ ] **Settings & Export/Import**.
- [ ] **Unit/Widget Test Coverage > 80% Domain/Data**.

### Phase 2: **Intelligence & Sync** (1-2 Bulan)
- [ ] **Supabase Integration**: Auth (Magic Link/Google), Schema Migration (SQL), RLS Policies.
- [ ] **Sync Engine**: Conflict Resolution (Last-Write-Wins + Server Timestamp), Background Sync (WorkManager/BackgroundFetch).
- [ ] **Energy Profiling**: Manual Input (Morning Lark / Night Owl / Biphasic) → Visual Energy Curve di Kalender.
- [ ] **Smart Scheduler V1**: Drag-drop "Optimize My Day" button → Reorder based on Energy Curve + Priority + Duration.
- [ ] **Micro-Commitment Button**: "Mulai 2 Menit" → Auto-break task → Start Timer.

### Phase 3: **AI-Native Features** (2-3 Bulan)
- [ ] **Supabase Edge Functions (Deno)**: Secure Proxy ke Vertex AI (Gemini 1.5 Flash/Pro).
- [ ] **AI Task Breakdown**: "Tulis Proposal" → AI generate 5 sub-tasks terstruktur + estimasi durasi.
- [ ] **AI Daily Planner (Voice/Text)**: "Besok meeting 10-12, mau selesain laporan, latihan 30menit" → Generate Full Schedule.
- [ ] **AI Retrospective**: Mingguan "Apa yg tercapai? Blocker apa?" → Insight & Saran minggu depan.

### Phase 4: **Growth & Platform** (Ongoing)
- [ ] **Widget Homescreen** (Android/iOS): Next Task, Timer Control, Streak.
- [ ] **Wear OS / WatchOS**: Timer control, Haptic feedback.
- [ ] **Team/Shared Workspaces** (Invite link, Shared Board, Comments).
- [ ] **Plugin/Extension System** (Custom AI Prompts, Webhooks, Notion/Obsidian Sync).

---

## 9. Success Metrics (KPIs)

| Phase | Metrik Utama (North Star) | Metrik Pendukung |
| :--- | :--- | :--- |
| **MVP (Ph1)** | **Daily Active Users (DAU)** > 100 (Internal/TestFlight) | Crash-free > 99.9%, App Size < 50MB (ARM64), Startup < 1.5s. |
| **Ph2 (Sync)** | **Weekly Retention (W2)** > 40% | Sync Success Rate > 99.5%, Conflict Rate < 1%. |
| **Ph3 (AI)** | **Task Completion Rate** > 65% | AI Feature Adoption > 30% DAU, Avg. Session Time > 8 menit. |
| **Ph4 (Growth)** | **Monthly Recurring Revenue (MRR)** > $1k (Freemium/Pro) | Churn < 5%/mo, NPS > 50, Viral Coefficient (K-factor) > 0.2. |

---

## 10. Monetization Strategy (Post-MVP)
*   **Free Tier (Forever):** Unlimited Local Activities, Timer, Export, Basic Categories, 1 Device.
*   **Pro Subscription ($3-5/bln / $30-50/thn):**
    *   Cloud Sync Unlimited Devices (Supabase).
    *   AI Features (Breakdown, Planner, Retrospective) - *Fair Use Policy*.
    *   Advanced Analytics (Heatmap, Correlation, Export PDF/CSV).
    *   Custom Themes/Icons, Widget Customization.
    *   Priority Support.
*   **Team Plan ($8-10/user/bln):** Shared Boards, Admin Console, SSO (SAML/OIDC), Audit Logs.

---

## 11. Risks & Mitigation

| Risiko | Probabilitas | Dampak | Mitigasi |
| :--- | :--- | :--- | :--- |
| **Flutter/Dart Breaking Changes** | Sedang | Tinggi | Pin versi di `pubspec.lock`. Upgrade terstruktur per quarter. Test matrix di CI. |
| **Supabase Pricing/Limit Changes** | Rendah | Sedang | Abstraksi Repository Interface. Bisa swap ke PostgreSQL lain (Neon, Railway, Self-hosted) tanpa ubah Domain/Presentation. |
| **AI Hallucination / Cost Spike** | Sedang | Sedang | Hard token limits per request. User "Approve" before save. Cache prompts. Local LLM fallback (llama.cpp/MLC) untuk Pro. |
| **Background Timer Reliability (Android/iOS)** | Tinggi | Tinggi | Gunakan `flutter_background_service` (Android Foreground Service) + `background_fetch`. Test di devices fisik (Xiaomi/Samsung/Oppo kill apps agresif). |
| **App Store Rejection (Background/Health)** | Sedang | Tinggi | Jangan claim "Health/Medical". Gunakan permission minimal. Siapkan *Appeal* docs untuk Foreground Service. |

---

## 12. Open Questions / Decisions Needed
1.  **Branding:** Nama final "Momentum" atau lain? Logo/Color Palette?
2.  **Timer Precision:** Butuh *Foreground Service* (Persistent Notification) di Android untuk akurasi background? (Ya, wajib untuk timer > 10 menit).
3.  **Initial Platform Focus:** Prioritaskan Mobile (Android/iOS) dulu, Web/Desktop follow? (Rekomendasi: Ya, Mobile First).
4.  **Auth MVP:** Anonymous Local Only (Ph1) → Magic Link/Google (Ph2)? (Rekomendasi: Ya).
5.  **Analytics:** Pakai apa? (Rekomendasi: **Tidak ada** default. Opt-in nanti pakai **PostHog** self-hosted / **Plausible** untuk privacy-first).

---

## 13. Appendix: Database Schema (Drift - Phase 1)
```dart
// lib/data/datasources/local/app_database.dart
@TableIndex(name: 'idx_activities_date_status', columns: {#date, #status})
class Activities extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 100)();
  IntColumn get durationMinutes => integer()(); // Planned duration
  IntColumn get actualDurationMinutes => integer().nullable()(); // Logged by timer
  TextColumn get categoryId => text().nullable()(); // FK to Categories
  TextColumn get notes => text().nullable()();
  IntColumn get status => integer().withDefault(Constant(0))(); // 0:Planned, 1:InProgress, 2:Done, 3:Paused, 4:Cancelled
  DateTimeColumn get date => dateTime().nonNull()(); // Local date (normalized to 00:00)
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  // Sync fields (Phase 2)
  TextColumn get remoteId => text().nullable()(); // UUID from Supabase
  IntColumn get version => integer().withDefault(Constant(1))(); // Optimistic locking
  DateTimeColumn get deletedAt => dateTime().nullable()(); // Soft delete
  IntColumn get syncStatus => integer().withDefault(Constant(0))(); // 0:Synced, 1:PendingCreate, 2:PendingUpdate, 3:PendingDelete
}

class Categories extends Table {
  TextColumn get id => text()(); // UUID or slug
  TextColumn get name => text().withLength(min: 1, max: 50)();
  IntColumn get colorValue => integer()(); // 0xFFRRGGBB
  IntColumn get iconCodePoint => integer().nullable()(); // IconData codePoint
  IntColumn get sortOrder => integer().withDefault(Constant(0))();
  BoolColumn get isSystem => boolean().withDefault(Constant(false))(); // Prevent delete default
}

class Settings extends Table {
  TextColumn get key => text()(); // 'theme', 'work_start_hour', etc.
  TextColumn get value => text()(); // JSON string
}
```

---

*Dokumen ini bersifat *living document*. Update tiap sprint planning & review.*