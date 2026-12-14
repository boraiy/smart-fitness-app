# Chapter 3: Methodology

> **Project under analysis:** **FIT PRO** (`fit_pro`), an AI-powered fitness application — Flutter client in `D:\Mobile-App-main`, integrated with the **Smart Fitness** FastAPI backend (`C:\Users\ASUS\Downloads\smart-fitness-backend\smart-fitness-backend`).
> **App version:** `1.0.0+1` · **Flutter:** 3.47.1 stable (Dart 3.13.1; SDK constraint `^3.12.2`) · **Platforms:** Android, iOS, Web, Windows, macOS, Linux.
> **Source of truth for this document:** a complete read of every file in `lib/`, `test/`, `android/`, `ios/`, `web/`, `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`, `.metadata`, `.flutter-plugins-dependencies`, plus the backend contract files (`app/recommendation/schemas.py`, `app/routers/recommendation.py`, `app/routers/live_cv.py`, `app/main.py`). Verified empirically with `flutter analyze` (**No issues found**) and `flutter test` (**17/17 tests passed**).

---

## 3.1 Research Design

### 3.1.1 Research type and objective

This project is an **applied software-engineering research/development study**: the design, implementation, and empirical verification of a cross-platform **AI-powered fitness mobile application** ("FIT PRO"). The research question the artifact answers is: *can a Flutter client reliably consume a real ML-based fitness recommendation backend (personalized nutrition + adaptive workouts + progression prediction) and a real-time computer-vision pose tracker, while remaining responsive, bilingual, themeable, and offline-resilient?*

The methodology combines:

1. **Development research** — building the system incrementally and documenting each change (see §3.2 and the change log in `DOCUMENTATION.md`, §14, listing 17 ordered changes from backend fixes to CV tracking fixes, ending at `flutter test 17/17`).
2. **Design science** — producing a reusable artifact (the app + `ApiService` + `FitnessPlan` parser) against an explicit contract (`POST /api/v1/rec/recommend`, `GET /api/v1/live/info`, `WS /api/v1/live/ws/track/{exercise}`, `POST /api/v1/nutrition/generate-plan`, `POST /api/v1/ai/chat`).
3. **Empirical evaluation** — an automated test suite (4 test files, 17 tests) run against a **real local HTTP capture server** and **widget tests**, plus `flutter analyze`, re-run for this document with clean results.

### 3.1.2 System under study and boundary

- **Unit of analysis:** the Flutter client application `fit_pro`. The backend is treated as an external dependency and is documented only through its **integration contract** (request/response shapes, endpoints, WebSocket protocol). Backend internals (ML training, food database, CV engine, Supabase persistence) are out of scope of the client but summarized where the client-visible behavior depends on them.
- **Actors:** a single **guest athlete** user (authentication is temporarily disabled; a stable guest identity is used); the **backend service**; **OS-level services** (camera, local persistent storage, network).
- **No human-subject data collection** occurs in the app itself; no analytics or telemetry is transmitted; user data are stored locally (`SharedPreferences`) and forwarded only to the configured backend for plan generation (§3.7).

### 3.1.3 Research questions (reconstructed from observable goals)

The codebase and `DOCUMENTATION.md` state the concrete goals verbatim; in research terms they are:

1. Replace hard-coded UI numbers with **outputs of a real recommendation model** (`POST /api/v1/rec/recommend`) and distribute `data` across all pages (dashboard, nutrition, workout). (`DOCUMENTATION.md` §1: "الباك إند هو مصدر الحقيقة".)
2. Persist user answers locally so onboarding is asked once and the plan can be **regenerated on next launch**; allow editing and **forced re-generation**.
3. Echo the raw model response in the terminal as `[MODEL RESPONSE] {...}`.
4. Bind workouts to **real computer vision**: stream camera frames to `WS /api/v1/live/ws/track/{EXERCISE}`, receive reps/form score/landmarks, render the skeleton, persist last result; support **front/back camera** with a persisted choice; make tracking reliable (portrait lock, correct rotation, mirroring, higher resolution, JPEG quality 62).
5. Keep auth disabled with a **stable guest UUID** (`00000000-0000-0000-0000-000000000001`, `guestUserId`) while leaving login/register screens intact.
6. Auto-detect a reachable backend URL; allow manual server configuration.
7. **Bilingual (English/Arabic) + RTL**, **dark/light theme**, **responsive** layouts with no overflow on small screens (tested at 360×640).

### 3.1.4 Scope

**In scope:** all 11 pages; the 2 services; localization; theming; navigation; local persistence; camera + WebSocket pipeline; platform configuration for 6 targets; the automated test suite; documented API contract.

**Out of scope / not implemented (verified in code):** real authentication enforcement; payment/checkout in the Store; persistence of water intake; persistence of chat history; Profile tab content; Store→Profile wiring on some pages; social login (Google/Apple buttons are placeholders); "Forgot Password" (no-op); real analytics; offline model inference (all ML/CV runs server-side).

---

## 3.2 Software Development Life Cycle (SDLC) Model

### 3.2.1 Model adopted: Iterative & Incremental + Agile-style cycles

The project does not follow a rigid waterfall. The observable process is **iterative and incremental**, organized in short cycles, with continuous testing:

```text
Analyze requirement / pain point
        │
        ▼
Design the screen/service change (mockup-faithful, model-driven)
        │
        ▼
Implement (Dart/Flutter; keep style/naming; Hot Restart)
        │
        ▼
Verify: flutter analyze  →  flutter test (17/17)  →  manual device check
        │
        ▼
Record change (change log in DOCUMENTATION.md)  →  next increment
```

Evidence in the artifact:

- **Scaffolding-first:** `.metadata` shows a standard `flutter create` skeleton for all six platforms, later customized; `lib/main.dart` and `ios/.../project.pbxproj` are listed as `unmanaged_files`.
- **Ordered change log** (`DOCUMENTATION.md` §14): 17 chronological increments (fix backend routers → confirm endpoints → `[MODEL RESPONSE]` → expand parser → bind home → add edit/refresh buttons → model-driven nutrition → model-first workout + CV → fix WS URL → prefill onboarding → add `ModelInputsPage` → add 🎚️ → fix overflow + test → 13/13 → front/back camera → fix tracking → 17/17).
- **Continuous verification:** `flutter analyze` clean; test count grows 13→17; `build/` artifacts show repeated `flutter test` runs.
- **Parallel platform targets:** all six platform folders kept buildable; analyzer excludes platform directories.

### 3.2.2 Project phases mapped to artifacts

| SDLC phase | What happens in this project | Artifacts |
|---|---|---|
| **Requirements Analysis** | Extract functional/non-functional requirements from product goals + backend contract | §3.3; `DOCUMENTATION.md` §1; backend `schemas.py` |
| **System Design** | Layered architecture: UI pages → services → backend; data-flow; persistence schema; API contract; CV pipeline | §3.4; architecture diagram; `api_service.dart`, `fitness_plan.dart` |
| **Implementation** | Dart/Flutter Material 3; StatefulWidget + `setState`; no external state-management lib | `lib/**`; §3.5 |
| **Testing** | Unit + widget tests on a real capture server; overflow test; CV math tests; CI-style `flutter analyze && flutter test` | `test/**`; §3.6 |
| **Deployment/Operations** | `flutter pub get && flutter run`; `--dart-define=API_BASE_URL=...`; backend via uvicorn on `:8000`; per-platform builds | `README.md`; `DOCUMENTATION.md` §3; platform folders |
| **Maintenance** | Cached plan invalidation via force-refresh; `clearSession()`; Hot Restart guidance; lints; change log | §3.5; §3.7; `analysis_options.yaml` |

### 3.2.3 Backend pipeline model (integrated downstream process)

The app triggers, but does not implement, the backend's own staged model. The backend `RecommendationMetadata` (`app/recommendation/schemas.py`) names its pipeline explicitly, and this is what `FitnessPlan` reads back:

```json
"pipeline": ["assessment", "nutrition", "workout", "adaptation", "progression"],
"phase_versions": {
  "phase_1": "1.0.0 (Biometrics & Energy Expenditure)",
  "phase_2": "2.0.0 (Egyptian Food Nutrition Planning)",
  "phase_3": "3.0.0 (Adaptive Resistance Workout)",
  "phase_4": "4.0.0 (Adaptive Feedback & Preferences)",
  "phase_5": "5.0.0 (Supervised ML Progression)",
  "phase_6": "6.0.0 (End-to-End Orchestration)"
},
"model_type": "Random Forest Classifier"
```

- **Phase 1 Biometrics:** BMI, BMR (Mifflin-St Jeor), TDEE, activity multiplier from training days, target calories (`goal` adjustment: `bulking` +12%, `maintenance` 0%, `cutting` −20% per backend docstrings), macro split. Surfaced by the app as `assessment.*` → `FitnessPlan.bmi/bmrKcal/tdeeKcal/caloriesTarget/proteinG/carbsG/fatG`.
- **Phase 2 Nutrition:** personalized meal plan (Egyptian food database; `food_name_arabic`), budget min/max + currency, `budget_feasible`, `actual_daily_cost`, `actual_*`, `warnings`. Surfaced by `NutritionPage`.
- **Phase 3 Workout:** adaptive resistance plan; `split_type`; `days[]`; per-exercise `sets/reps/rest_seconds`, `exercise_name_ar`, `exercise_type`, `cv_key`; warmup; fallback exercises; `training_days`. Surfaced by `WorkoutPage`.
- **Phase 4 Adaptation:** preference learning & safety substitution summary (`adaptation` in response; backend endpoints `/feedback/workout`, `/workout/adapt`, etc. — **not called by this app**).
- **Phase 5 Progression:** **Random Forest Classifier** `MLProgressionService`; `ProgressionPrediction.action ∈ {INCREASE_LOAD, INCREASE_REPS, MAINTAIN, DELOAD}`, `confidence`, `probabilities`, `safety_override`, `explanation`. Surfaced by `FitnessPlan.progressionAction/progressionConfidence`. `ProgressionAction` in backend; actions shown verbatim.
- **Phase 6 Orchestration:** single `POST /api/v1/rec/recommend` returning `StandardResponse[RecommendationResponse]`; `metadata.fallback_used`, `metadata.safety_override`, `metadata.model_used`, `metadata.timestamp`. The app's own additional **client-side fallback** is `POST /api/v1/nutrition/generate-plan` and, for workouts, `GET /api/v1/live/info` + built-in `FitnessPlan.defaultExercises`.
- **Live CV pipeline** is a separate per-frame loop over `WS /api/v1/live/ws/track/{exercise}` using MediaPipe landmarks (backend); 8 `ExerciseType`s. (§3.4.6, §3.5.)

---

## 3.3 Requirements Analysis

### 3.3.1 Functional requirements (FR) — as implemented and verified

**App shell (`main.dart`, `FitProApp`)**
- FR-01 App initializes bindings; `ApiService.init()` → `detectBestBaseUrl()` → `ensureGuestSession()`; locks orientation to **portraitUp**; runs `MaterialApp(title 'Fit Pro')`.
- FR-02 `MaterialApp` with `AppLocalizations` (en/ar), `GlobalMaterialLocalizations`, `GlobalWidgetsLocalizations`, `GlobalCupertinoLocalizations`; `localeResolutionCallback` picks matching `languageCode` else `en`.
- FR-03 Theme: `useMaterial3`, seed `0xFF7CFF00`, light scaffold `0xFFF4F7F4`, dark scaffold `0xFF07100D`, **`ThemeMode.dark` default**, `_toggleTheme()`; `debugShowCheckedModeBanner=false`.
- FR-04 Language switching `onLocaleChanged(Locale)`; `isArabic` drives **RTL/LTR** per-widget (`TextDirection`), Arabic labels; language toggle on Splash; arrow directions kept LTR.

**Splash (`SplashPage`)**
- FR-05 Animated-splash-style screen: full-bleed `assets/images/cbum.png`, gradients/overlays, `FIT PRO` brand, AI-powered badge, title/description (translated), **Get Started**.
- FR-06 Theme + language toggles; backend-server settings entry (`ApiService.showServerSettingsDialog`) showing current `baseUrl`.
- FR-07 **Get Started routing:** if `onboarding_complete == true` **and** `onboarding_profile != null` → `ApiService.ensurePlan()` → `DashboardPage` (`pushReplacement`); else → `UserInfoPage(userId: guestUserId, fullName: 'Guest Athlete')`.

**Onboarding**
- FR-08 `UserInfoPage` 3-step wizard: (0) **Body** height 140–220 cm, weight 40–150 kg, age 13–80 (sliders; defaults 175/75/26); (1) **Gender** `Male|Female` (default Male); (2) **Goal** `Lose Weight|Build Muscle|Endurance|Flexibility` (default Build Muscle); back button; 3-segment progress; Continue/Let's Go; `_isSaving`; **prefill from saved `onboarding_profile`** (clamped; goal/gender normalized incl. `cutting/bulking/endur/flex`); Continue saves `user_id, age, gender, weight_kg, height_cm, goal, activity_level:'active'`, **merges** with previous profile (spread `...?previousProfile`, never wipes extra keys), navigates `pushReplacement` → `ModelInputsPage`. The model is **not** called here.
- FR-09 `ModelInputsPage` second onboarding screen: **training_days 2–5** (default 3), **meals_per_day 3–6** (default 4), **fitness_level** `beginner|intermediate|advanced` (default beginner), **minimum_budget / maximum_budget** (defaults 0 / 200; numeric; parsed int; fallback 0/200), **currency** (default `EGP`, trimmed/uppercased; empty→EGP); prefills from saved profile; validates **maximumBudget > minimumBudget** else red SnackBar; merges + saves profile; `markOnboardingComplete()`; calls `generateRecommendation(...)` with **25 s outer timeout** (failure does not block navigation; `[Model] still running; dashboard will retry from cache`); green SnackBar; `pushReplacement` → `DashboardPage`; 4-segment progress.
- FR-10 Backend field clamping in `ApiService.ensurePlan` and `ModelInputsPage` to match backend `RecommendationRequest` bounds to avoid HTTP 422: `height 1–300`, `weight 1–500`, `age 1–120`, `training_days 2–5`, `meals_per_day 3–6`, budgets ≥ 0, `maximum_budget ≥ minimum_budget`, `fitness_level/goal/sex` enums.

**Recommendation / plan (`ApiService` + `FitnessPlan`)**
- FR-11 `POST /api/v1/rec/recommend` with exactly these keys (and nothing else; no `feedback_history`/`progression_input`/`workout_structure`): `user_id, height, weight, sex, age, fitness_level, goal, meals_per_day, training_days, minimum_budget, maximum_budget, currency`. Timeout **120 s**. `Content-Type`/`Accept: application/json`.
- FR-12 **Value mapping:** `sex = gender.toLowerCase()=='female' ? 'female':'male'`; `goal → _goalToModel`: contains `lose|cut`→`cutting`; `build|muscle|bulk`→`bulking`; else `maintenance` (checked lowercase); UI `Build Muscle`→`bulking`, `Lose Weight`→`cutting`, `Endurance/Flexibility/…`→`maintenance`. `fitness_level` passed through lowercased; budgets as ints; currency uppercase.
- FR-13 **In-flight de-duplication:** `_recommendInFlight` — concurrent callers share one Future; reset on completion.
- FR-14 **Caching:** result `data` (unwrapped) persisted to `recommendation_plan`; `_runRecommendation` caches even if the calling page closed; `ensurePlan(force:)` semantics (see §3.7.4): cache-first; regenerate from saved profile; `force` always calls model; on server failure + `force`, returns old cache; `[MODEL RESPONSE] <raw body>` printed via `print` (stdout) for `/api/v1/rec/recommend`; `[Plan] cached model response: …`; `[Plan] FORCE REFRESH…`; `[Plan] no cache…`; `[Plan] no saved answers found; using demo values for refresh`.
- FR-15 **Demo fallback profile** for old installs (no `onboarding_profile`): `age=26, gender=Male, weight_kg=75, height_cm=175, goal=Build Muscle, fitness_level=beginner, training_days=3, meals_per_day=4, minimum_budget=0, maximum_budget=200, currency=EGP`.
- FR-16 **Nutrition fallback:** if `/rec/recommend` fails, `POST /api/v1/nutrition/generate-plan {weight_kg, height_cm, age, gender, activity_level:'active'}` (40 s); still `savePlan`.
- FR-17 **Response parsing (`FitnessPlan.fromMap`):** accepts wrapped `{success,message,data}` and raw; `_unwrap` unwraps `data`/`plan` up to 3 levels guarded by `_looksLikePlan`; aliases for sections (`nutrition|nutrition_plan|diet|meal_plan`, `workout|workout_plan|training_plan|training`, `macros|macro_targets`); multi-key lookups with ordered precedence; numeric strings sanitized (`[^0-9.\-]` stripped); defaults (see §3.4.4). Workout exercises: `today.first day` + flat lists; `ExerciseItem` multi-key name/CV extraction; sets/reps/rest formatting `"X sets × Y reps · Zs rest"`; `normaliseCvKey` + aliases + `inferCvKey`; `defaultExercises`.
- FR-18 **DashboardPage:** greeting + user name; 3 header actions + logout; **edit body data** (→`UserInfoPage` prefilled); **edit model inputs** (→`ModelInputsPage`); **refresh** (`ensurePlan(force:true)`, spinner, SnackBar success/failure); **model status line** `AI plan ready • X kcal/day • N exercises`; **calories card** (target + actual/plan total + ring, progress=actual/target clamp 0–1, fallback 0.73); **3 macro cards** P/C/F with actual + bars + fallbacks; **AI MODEL OUTPUT card** (BMI/BMR/TDEE, actual kcal+macros, split, training days, progression action + confidence %, meals count, model type, first 2 warnings); **Today's workout card** (title, `N exercises • M min • K kcal`, play→Train; fallbacks 8/45/380); **Water card** (8 cups, starts at 6, tap to fill/clear, **local only, not persisted**, static `1.8L / 3L`); **AI Coach card**; **bottom nav** Home/Train/Nutrition/Store/Profile (Profile no-op); Profile tab no-op; **Logout** → `clearSession()` → `LoginPage`.
- FR-19 **NutritionPage:** `ensurePlan()`; **Daily target** progress + `% reached` + actual/target; **macros** P/C/F (actual vs target, clamped); **budget card** `OK/HIGH`, cost `EGP`, `budget_feasible`, replacing fiber; **Meal Timeline**; **meals from `nutrition.meals`** (not hard-coded): localized names (`Breakfast→الفطار, Lunch→الغداء, Dinner→العشاء, Snack→سناك, Pre-Workout→قبل التمرين`), `meal.calories`, foods `name (quantity servingUnit)` joined `•`, Arabic food names when `isArabic`, `No foods listed/لا توجد أطعمة`, **`No meals in the current plan yet./لا توجد وجبات في الخطة الحالية.`** when empty; time slots cycle `7:30 AM, 10:00 AM, 1:00 PM, 4:30 PM`; static date `Thursday, Aug 7 / الخميس، ٧ أغسطس`; image placeholder; own bottom nav; fallbacks calories 2200 / P160 C220 F73; `_selectedIndex=2`.
- FR-20 **WorkoutPage:** exercise source order **1) `workout.days[].exercises` (model) → 2) `GET /api/v1/live/info` → 3) `FitnessPlan.defaultExercises`**; source label `model plan|backend|built-in`; exercise queue (number, title, `sets • CV`, Active); select/prev/next; **Play → `LiveWorkoutPage`**; **CV key:** `normaliseCvKey(cvExercise) ?? inferCvKey(name)`; `isArabic` name; **last CV result** `Last AI session: R reps • form F / آخر نتيجة AI…`; `CV: <KEY>`; **non-functional preview** with static `_PosePainter` skeleton + hard-coded `7/10`, `92` form score + `AI DETECTION ON`; `_isPlaying` toggled internally, not wired to CV; **built-in fallback exercises** (Incline Dumbbell Press/PUSH_UP, Dumbbell Goblet Squat/SQUAT, Dumbbell Reverse Lunge/LUNGE, Dumbbell Shoulder Press/SHOULDER_PRESS; `3 sets × 10/12 reps`, Arabic names); `openWorkoutPage` helper; bottom nav (Store/Profile no-op); **overflow-safe layout** (Flexible/ellipsis/maxLines/minHeight 72; tested 360×640).
- FR-21 **LiveWorkoutPage (Live AI Camera):** `exerciseKey`, `exerciseName`, `isArabic`; camera **permission requested once**; **front/back toggle** persisted `cv_camera_direction=front|back`, default back; **lens fallback** to only available + info message + truthful toggle + persisted actual; **camera switching** stops stream, disposes controller, re-opens, **keeps socket**; **`ResolutionPreset.medium`**; **`imageFormatGroup`: iOS `bgra8888`, else `yuv420`**; `enableAudio=false`; **`cvFrameTransform`** (`rotation=sensorOrientation%360`, `mirror=front`); **`pickCameraDescription`**; **frame pipeline** JPEG→decode; **BGRA→RGB**; **YUV420→RGB** (ITU-R BT.601 full-range coefficients `1.402, 0.344136, 0.714136, 1.772`, chroma half-res `x>>1,y>>1`, strides, `-128`, clamp 0–255); **rotate `copyRotate`**; **mirror `flipHorizontal`**; **`img.encodeJpg(quality:62)`**; **base64** on socket; **throttle 220 ms**; `_processingFrame` guard; **`_LivePosePainter`** (BoxFit.cover scaling, `visibility≥0.25`, normalized vs pixel coords, `connections`, joints 3.4, bones 3.2 neon `0xFF72FF00`); **WS** `WebSocketChannel.connect`, `channel.ready`, reconnect button; **reads** `reps, form_score, progress, phase, orientation, tips, landmarks, connections, frame_width, frame_height, error`; **REPS/FORM** cards; progress bar `progress/100`; tip first; **`error`→tips**; **`saveLastCvResult({exercise, reps, form_score, progress, saved_at})`** when reps change; **status** `AI TRACKING/OFFLINE`, `sent N`, `results M`, lens/phase/orientation; **Retry**; **`_start`** reads saved lens; **`_closeSocket`/`_disposeCamera`**; **`unawaited`**; portrait-locked app; **`Reconnect`**.
- FR-22 **AI Coach (`AICoachPage`):** chat UI; **4 seeded demo messages** (no persistence); send (non-empty); auto-scroll; time `h:mm AM/PM`; **`ApiService.chat` → `POST /api/v1/ai/chat {query}` (30 s)**; reads `data['response']`; **fallback `Got it! Keep training consistently and progressively overload.`**; error `I couldn't reach the coaching server. …`; **RTL auto-detect** regex `[\u0600-\u06FF]`; input 1–4 lines; header `FitPro AI Coach`, `Online · Powered by GPT-4`, `Ask your AI coach...`. (App does not actually use GPT-4; label is static.)
- FR-23 **Store (`StorePage`):** supplement store; **6 hard-coded products**; categories `All/Protein/Creatine/Pre-Workout/Vitamins/Recovery` (AR equivalents); **search** name+brand; **premium banner 20% OFF**; grid 2-col; badges `BEST SELLER/TOP RATED/NEW/POPULAR` (+AR); prices `$`; ratings; `add` icon **no checkout**; empty state; missing images `errorBuilder`; bottom nav; `_selectedIndex=3`.
- FR-24 **Login (`LoginPage`):** email + password; obscure toggle; required check; **`POST /api/v1/auth/login {email,password}` (30 s)**; `saveSession(data)`; error + SnackBar; `_isSubmitting`; server-settings dialog; **Forgot Password no-op**; **Google/Apple no-op**; → Register; → `DashboardPage`. **Not reached in guest mode.**
- FR-25 **Register (`RegisterPage`):** `Form`; **username, email, phone, password, confirmPassword**; validators `requiredField`, email regex `^[\w.+-]+@[\w-]+\.[\w.-]+$`, phone `^\+?[0-9]{8,15}$` (spaces stripped; input filter `[0-9+]`), password ≥6, confirm match; obscure toggles; **`POST /api/v1/auth/signup {full_name,username,email,phone,password}` (30 s)**; `saveSession`; → `UserInfoPage(userId, fullName, email, phone)`; → Login `pushAndRemoveUntil(route.isFirst)`.
- FR-26 **Session:** `ensureGuestSession()` creates `auth_user_id=guestUserId`, `auth_full_name=Guest Athlete`, migrates `guest-demo`→UUID; `saveSession`, `session()`, `userId()`, `fullName()`, `markOnboardingComplete`, `isOnboardingComplete`, `clearSession()`.
- FR-27 **Server settings:** `showServerSettingsDialog`/`setBaseUrl`/`testConnection`; persisted `api_base_url`; `ApiService.baseUrl`.
- FR-28 **Exercise catalogue:** `fetchExercises()` `GET /api/v1/live/info` (8 s; optional `EXERCISES_PATH` dart-define first; accepts `supported_exercises|exercises|data`; non-empty list); `liveSocketUrlFor(Uri.encodeComponent(exercise.toUpperCase()))`; `liveSocketUrl`; `ws(s)` scheme from `http(s)`.
- FR-29 **CompleteOnboarding** `POST /api/v1/auth/onboarding` (40 s; `activity_level`, `fitness_goal`, `medical_conditions:[]`, `equipment_available:['None']`) — **exists, not called by any page**.

### 3.3.2 Non-functional requirements (NFR) — as implemented

- **NFR-Reliability/Resilience:** total `try/catch`; `TimeoutException`; per-endpoint timeouts; graceful `ApiResult.failure`; never-crash frame handling; cached plan survives server downtime; **no-cache→null**; offline fallbacks (nutrition endpoint; exercise catalogue; built-ins); `mounted` checks; `unawaited`; `catchError`; `errorBuilder` for images; default values for every parsed field.
- **NFR-Performance:** one model call (in-flight sharing); cache reuse; **frame throttle 220 ms**; `_processingFrame`; `ResolutionPreset.medium`; JPEG **quality 62**; small payloads; async `SharedPreferences`; no setState on unmounted; list views; overflow fixes; no big builds in app code.
- **NFR-Portability:** 6 targets; web `127.0.0.1:8000`; Android emulator `10.0.2.2`/real `192.168.1.3`; `kIsWeb`; `defaultTargetPlatform`; `Uri` handling; **`usesCleartextTraffic=true`** (Android) + **`NSAllowsArbitraryLoads=true`** (iOS) for `http://` backend on LAN (development).
- **NFR-Security/Privacy (current state):** no secrets in code; no auth header sent; tokens stored but unused; `Uri.encodeComponent`; **no telemetry**; data leaves device only to configured backend; guest UUID not sensitive. (No encryption of local prefs; no production auth; documented as temporary.)
- **NFR-Camera:** permission handled by OS + camera plugin; single request; portrait lock; rotation/mirror correctness; single-lens devices; no audio; cleanup on dispose; `CameraAccessDenied*` mapping.
- **NFR-UX:** bilingual EN/AR + RTL/LTR; dark/light; responsive + **no overflow on 360×640**; `BouncingScrollPhysics`; `SafeArea`; animated selections; snackbars; loading states; `mounted`; retry; back navigation.
- **NFR-Maintainability:** layered services; private helpers; `ApiResult`; typed models; ordered key fallbacks; named constants; doc comments; lints `flutter_lints`, exclusions; `// ignore: avoid_print`; no state-management dependency.
- **NFR-Testability:** injectable base URL; `SharedPreferences.setMockInitialValues`; real loopback `HttpServer`; `_RealHttpOverrides`; pure top-level CV functions; widget tests.
- **NFR-Observability:** `debugPrint` `[API]`, `[Plan]`, `[CV]`, `[Exercises]`, `[Onboarding]`, `[Dashboard]`, `[Model]`, `print [MODEL RESPONSE]`, `[Plan] cached…`; verbose UI diagnostics in Live CV.

### 3.3.3 Constraints & assumptions

- Backend must run (uvicorn `app.main:app` on `:8000`) and reachable; phone+computer same LAN for real devices; guest UUID row assumptions noted in code comments; backend `RecommendationRequest` ranges; `maximum_budget ≥ minimum_budget`; `meals 3–6`, `training 2–5`.
- Backend response may be **wrapped or raw**; `success:false`→failure; non-2xx→failure; 422 `detail` string/list mapping; unknown JSON keys tolerated (`extra ignore` server-side; client ignores unknown).
- Auth temporarily disabled; guest UUID; `hard lines` not applicable.
- Portrait-only app for CV reliability; device needs camera for Live; camera permission; frames `YUV420`/`BGRA8888`/`JPEG`.
- Assets referenced must exist; several are missing (see §3.4.9/§3.5) but `errorBuilder` + graceful fallbacks keep UI alive; `animated_splash_screen` declared but unused; **no network image**.
- No Git repo in `D:\Mobile-App-main`; changes local.
- Release Android signing currently **debug keys**; `kotlin.incremental=false` (Pub cache on `C:`, project on `D:`); Java/Kotlin JVM 17; `android.newDsl=false`, `builtInKotlin=false`.

---

## 3.4 System Design

### 3.4.1 High-level architecture

```text
┌──────────────────────────────────────────────────────────────────────────┐
│                           Flutter App (FIT PRO)                          │
│                                                                          │
│   SplashPage ─► UserInfoPage ─► ModelInputsPage ─► DashboardPage         │
│   (also LoginPage ↔ RegisterPage — present, guest mode bypasses)         │
│                                                                          │
│   DashboardPage (home + bottom nav)                                      │
│     ├─► NutritionPage            (nutrition from model)                  │
│     ├─► WorkoutPage              (model-first exercises + CV keys)       │
│     │     └─► LiveWorkoutPage    (camera + WebSocket + skeleton)         │
│     ├─► AICoachPage              (chat → /api/v1/ai/chat)                │
│     ├─► StorePage                (static supplement store)               │
│     ├─► UserInfoPage / ModelInputsPage (edit; re-run model)              │
│     └─► LoginPage (logout)                                               │
│                                                                          │
│   Services:                                                              │
│     ApiService      (lib/services/api_service.dart)                      │
│       HTTP(http) + WebSocket(web_socket_channel) + SharedPreferences     │
│     FitnessPlan     (lib/services/fitness_plan.dart)                     │
│       JSON → UI models; tolerant parsing; CV-key mapping; fallbacks       │
│                                                                          │
│   Cross-cutting: AppLocalizations(en/ar,RTL) · Theme(dark/light) ·       │
│                  SystemChrome(portraitUp) · no state-mgmt lib            │
└──────────────────────────────────────┬───────────────────────────────────┘
                                       │ REST(JSON)/WebSocket
                                       ▼
┌──────────────────────────────────────────────────────────────────────────┐
│             Smart Fitness Backend — FastAPI :8000 (external)             │
│  GET  /health                                                            │
│  POST /api/v1/rec/recommend            (ML recommendation; Phase 1-6)    │
│  GET  /api/v1/live/info                (CV catalogue + WS contract)      │
│  WS   /api/v1/live/ws/track/{exercise} (live pose CV; base64 frames)     │
│  POST /api/v1/nutrition/generate-plan  (deterministic fallback)          │
│  POST /api/v1/ai/chat                  (AI coach)                        │
│  POST /api/v1/auth/login | /signup | /onboarding                         │
│  (+ backend-only: /api/v1/rec/feedback/*, /workout/*, /ml/*,             │
│     /nutrition/replace*, /api/v1/workouts, /nutrition, /ai, /auth …)     │
└──────────────────────────────────────────────────────────────────────────┘
```

**Design principle (stated in `DOCUMENTATION.md`):** *the backend is the source of truth*; every UI value comes from `data` of `/rec/recommend` or `/live/info`; placeholders exist only as safe fallbacks.

### 3.4.2 Layering & state management

- **Presentation:** `lib/pages/*.dart` — `StatelessWidget`/`StatefulWidget`; `setState`; no `provider`/`riverpod`/`bloc`.
- **Service/logic:** `lib/services/api_service.dart` (`ApiService`, static; `_()` private ctor) + `lib/services/fitness_plan.dart` (immutable models).
- **Persistence:** `SharedPreferences` (async, JSON-encoded strings for maps/lists).
- **Localization:** `lib/app_translation.dart`.
- **Navigation:** `Navigator.push/pushReplacement/pushAndRemoveUntil`, `MaterialPageRoute`; no named routes; no router package; callbacks `onLocaleChanged`/`onThemeChanged` bubbled from `FitProApp`.
- **Errors:** `ApiResult {success, message, data, error, statusCode}` + `ApiResult.failure`; `_httpMessage`; `_detailMessage`.

### 3.4.3 Data flow (end-to-end)

```text
User inputs (UserInfoPage + ModelInputsPage)
        │  saveProfile(merge) ; markOnboardingComplete
        ▼
SharedPreferences: onboarding_profile
        │
        ▼
ApiService.ensurePlan(force?)
   ├─ cached recommendation_plan (unless force)
   ├─ else POST /api/v1/rec/recommend (saved profile; demo fallback)
   ├─ persist recommendation_plan ; print [MODEL RESPONSE]
   └─ fallback POST /api/v1/nutrition/generate-plan
        │
        ▼
FitnessPlan.fromMap()  ──►  DashboardPage · NutritionPage · WorkoutPage
        │
        ▼ (WorkoutPage Play)
LiveWorkoutPage ── WS /track/{EXERCISE} (base64 JPEG @ ≤220ms; rotated+mirrored)
        │ receive reps/form_score/landmarks/connections/…
        ▼
render _LivePosePainter ; saveLastCvResult → last_cv_result → WorkoutPage
```

### 3.4.4 Domain models (`fitness_plan.dart`)

**`FitnessPlan`** (immutable; `fromMap`; `raw` original):
| Field | Source keys (precedence order) | Default |
|---|---|---|
| `caloriesTarget:int` | assessment→nutrition→workout→root: `target_calories, daily_calories, calories_target, calorie_target, target_kcal, calories, kcal, tdee_kcal` | `2200` |
| `proteinG` | `target_protein_g, protein_g, protein, protein_grams` | `98` |
| `carbsG` | `target_carbs_g, carbs_g, carbs, carbohydrates` | `145` |
| `fatG` | `target_fat_g, fat_g, fat, fats` | `42` |
| `bmi` | assessment `bmi` | `0` |
| `bmrKcal` | assessment/root `bmr_kcal, bmr` | `0` |
| `tdeeKcal` | assessment/root `tdee_kcal, tdee` | `0` |
| `actualCalories` | nutrition/root `actual_calories_g, actual_calories, calories_g` | `0` |
| `actualProteinG/CarbsG/FatG` | nutrition/root `actual_X_g, X_g` | `0` |
| `workoutTitle` | today/workout/root `day_name, title, name, split_type, focus, workout_name` | `Upper Body Push` |
| `splitType` | workout `split_type` | `''` |
| `trainingDays` | workout/assessment/root `training_days` | `3` |
| `workoutMinutes` | today/workout/root `duration_minutes, total_minutes, minutes, duration` | `45` |
| `workoutCalories` | today/workout/root `calories_burned, burned_calories, workout_calories, kcal_burned` | `380` |
| `exercises` | see below | `[]` |
| `progressionAction` | progression `action` | `''` |
| `progressionConfidence` | progression `confidence` | `0` |
| `modelType` | metadata/root `model_type` | `''` |
| `warnings` | root `warnings[]` | `[]` |
| `meals` | nutrition `meals[].meal_name` | `[]` |
| `nutritionMeals` | nutrition `meals[]` → `NutritionMeal` | `[]` |
| `nutritionWarnings` | nutrition `warnings[]` | `[]` |
| `actualDailyCost` | nutrition `actual_daily_cost` | `0` |
| `budgetFeasible` | nutrition `budget_feasible` | `true` |

**`NutritionMeal`** `{name(meal_name|name|title, 'Meal'), foods[], calories(meal_calories|calories), proteinG(meal_protein_g|protein_g), carbsG, fatG, cost(meal_cost|cost)}` + `localizedName(isArabic)` + `description(isArabic)`.
**`NutritionFood`** `{name(food_name|name,'Food'), nameArabic(food_name_arabic|name_ar|name_arabic), quantity, servingUnit(serving_unit), calories(calories|kcal), proteinG, carbsG, fatG, cost, servingWeightG(serving_weight_g)}` + `displayName` + `servingLabel` (`"qty unit"`).
**`ExerciseItem`** `{name, arabicName, sets, arabicSets, cvExercise}` + `toUiMap`, `supportedCvKeys`, `fromJson`, `normaliseCvKey`, `inferCvKey`, `_prettyName`, `defaultExercises`, `exercisesFallbackTitle`.
- **Name keys:** `exercise_name, name, exerciseName, title, exercise, label, workout_name`.
- **Arabic keys:** `exercise_name_ar, name_ar, arabic_name, arabicName, name_arabic`.
- **Sets/reps:** `sets|set_count|num_sets|default_sets`, `reps|reps_per_set|repetitions|default_reps`, `rest_seconds|restSeconds|rest`; output `"X sets × Y reps"`, `"X sets"`, `"Y reps"`, else `sets_reps_duration|sets_reps|prescription|instructions|description`, else `3 sets × 10 reps`; `+ " · Zs rest"`; `arabic_sets|sets_ar|arabicSets`; Arabic default `٣ مجموعات × ١٠ تكرارات`.
- **CV key keys:** `cv_key, cvKey, cv_exercise, cvExercise, tracking_key, exercise_type, code, key`.
- **String items** → `_prettyName`, `PUSH_UP`, `3 sets × 10 reps`; **non-map** → `Exercise`, `PUSH_UP`.
- **`supportedCvKeys`:** `BICEP_CURL, SQUAT, LUNGE, PUSH_UP, SUPERMAN, SHOULDER_PRESS, DIPS, PLANK`.
- **`normaliseCvKey`:** uppercase, `-`→`_`, space→`_`; aliases `PUSHUP→PUSH_UP, PUSH_UPS→PUSH_UP, PUSHUPS→PUSH_UP, BICEP_CURLS→BICEP_CURL, SQUATS→SQUAT, LUNGES→LUNGE, PLANKS→PLANK, SHOULDER_PRESSES→SHOULDER_PRESS, SUPERMANS→SUPERMAN, CHAIR_DIPS→DIPS, DIP→DIPS`; must be in set else `null`.
- **`inferCvKey`** (lowercase contains; EN+AR; order SQUAT→LUNGE→SHOULDER_PRESS→DIPS→PLANK→SUPERMAN→BICEP_CURL→PUSH_UP; **default `PUSH_UP`**):
  - SQUAT: `سكوات, هاك, squat, leg press, step-up, step up`
  - LUNGE: `لنج, lunge, split, بلغاري`
  - SHOULDER_PRESS: `كتف, shoulder, overhead, lateral raise, front raise, deltoid`
  - DIPS: `ديبس, dip`
  - PLANK: `بلانك, plank, crunch, core, بطن`
  - SUPERMAN: `سوبرمان, superman, row, deadlift, back extension, ظهر`
  - BICEP_CURL: `كيرل, curl, bicep, tricep`
  - PUSH_UP: `بريس, فراشة, push, bench, chest, صدر`
- **Exercise extraction `_todayExercises`:** `today.exercises`, `workout.exercises`, root `exercises`, `workout_exercises`, `recommended_exercises`, `workout.exercises`, `plan.exercises`; `parseExercises` accepts list, map w/ `exercises|items|results|supported_exercises|data|workout_exercises`, or day-maps w/ own `exercises`. App uses **first day only**.
- **`_unwrap`**, **`_looksLikePlan`**, **`_nestedMap`**, **`_firstString`**, **`_firstNum`**, **`_firstBool`** helpers (multi-key; case-preserved; trimmed; numeric-string sanitize).

### 3.4.5 `ApiService` design

- Static façade; `ApiResult`.
- **Config:** `_envBaseUrl` (`String.fromEnvironment('API_BASE_URL')`, compile-time `--dart-define`); `_envExercisesPath` (`EXERCISES_PATH`); persisted `api_base_url`; `_defaultBaseUrl`: web→`http://127.0.0.1:8000`; Android→`http://192.168.1.3:8000`; else `http://127.0.0.1:8000`; `baseUrl` strips trailing `/`; `websocketBaseUrl` `http→ws`,`https→wss`.
- **`init()`** once; **`detectBestBaseUrl({candidates})`** ordered: `API_BASE_URL`, stored, Android `10.0.2.2`+`192.168.1.3`, else `127.0.0.1`; `GET /health` 2 s timeout; first 2xx wins (memory only); `[API] auto-selected…`; `[API] no reachable server…`; `setBaseUrl` persists/clears.
- **Base URL dialog**, `testConnection` `GET /health` 8 s → bool; SnackBar.
- **HTTP `_get`/`_post`:** `Accept`/`Content-Type`, JSON, `jsonDecode` safe, **2xx + `success!=false`** rule, **`data` unwrapping** (`decoded.containsKey('data') ? decoded['data'] : decoded`), `message`/`detail`, `error`, `statusCode`; timeouts; `Cannot reach the server at $baseUrl…`; `[API] ->`, `[API] <-`, `[API] !!`.
- **`_httpMessage`:** 401/403 sign in; 404; 422; 500; default `Request failed (HTTP n)`. **`_detailMessage`** FastAPI `detail` string | list `{loc,msg}` → `field: msg`.
- **Timeouts per call:** health 2/8 s; `fetchExercises` 8 s; `generateRecommendation` **120 s**; `generateNutritionPlan` 40 s; `completeOnboarding` 40 s; `login`/`signup` 30 s; `chat` 30 s; `_get` 20 s; `_post` 20 s; `ModelInputsPage` adds **25 s** outer.
- **Persistence keys** (SharedPreferences) — full table in Appendix A.
- **`clearSession()`** removes session + onboarding flag + plan + tokens; **keeps** `onboarding_profile`, `api_base_url`, `last_cv_result`, `cv_camera_direction`. **not called internally except logout**; logout then `ensureGuestSession` on next start.
- **Auth (dormant):** `signup`, `login`, `saveSession`, `session`, `completeOnboarding`; tokens persisted; **no `Authorization` header attached**; auth screens not in guest flow.

### 3.4.6 Live-CV subsystem design

```text
Camera(CameraDescription, portrait, medium, no-audio, yuv420/bgra8888/jpeg)
  → _onCameraFrame (throttle 220ms, single-flight)
  → _encodeFrame → img.Image
      JPEG decode | BGRA→RGB | YUV420→RGB(BT.601)
  → _prepareFrameForServer: cvFrameTransform {rotation=sensorOrientation%360, mirror=front}
      → img.copyRotate → img.flipHorizontal(mirror) → img.encodeJpg(q62)
  → base64 → WebSocket sink (text)
WS response JSON → _onSocketMessage
      reps, form_score, progress, phase, orientation, tips, landmarks, connections,
      frame_width, frame_height, error, (+ backend extras ignored by app)
  → setState; _LivePosePainter; saveLastCvResult
```
Front camera mirrors **sent** frame; preview **not** re-flipped; `cvFrameTransform(null)→(0,false)`.

### 3.4.7 Navigation map

(see §3.3.1 FR-07/08/09/18–25) `Splash→{Dashboard|UserInfo→ModelInputs→Dashboard}`; `Login→Dashboard`, `Login→Register→UserInfo`; Dashboard `pushReplacement` Train/Nutrition/Store; `push` edit + AI Coach; `pushReplacement` logout→Login; Workout `push`→Live, `pushReplacement` Home/Nutrition; Nutrition `pushReplacement` Home/Train/Store; Store `pushReplacement` Home/Train/Nutrition; `LiveWorkoutPage` `pop`. Bottom nav recreates pages.

### 3.4.8 UI/theme design

Neon green `0xFF72FF00` (pages/login/store/AI/workout/live) & `0xFF7CFF00` (theme seed + splash); accents `0xFFFFA21A` (carbs/orange/new), `0xFFFF684D` (fat/red), `0xFF38BFFF/0xFF36AFFF/0xFF5EC7FF/0xFF3185AC/0xFF173B4C` (water/budget blue), `0xFF4C9E00`, `0xFF4285F4`, `0xFF55C8FF`, `0xFFFF5C6C/0xFFFF5252`, `0xFFB00020`, `0xFF1B5E20`, `0xFF8BFF38`, `0xFF5EC7FF`. Dark/light palettes per page (backgrounds `0xFF07100D/0xFFF4F7F4`, `0xFF080908/0xFFF5F8F5`, `0xFF090909`, `0xFF020B08`, `0xFF191A19`, `0xFF0B0C0B`, `0xFF101B0D/0xFFF3FAEE`, `0xFF090A09`, `0xFF080909`, `0xFF07130F`, cards `0xFF191919`, borders `0xFF1B3B27/0xFFD5E4D8/0xFF252725/0xFFDCE5DD/0xFF292A29…`). `BorderRadius` 10–24; `SafeArea`; `BouncingScrollPhysics`; Material3; `w900` heavy; `CustomPaint` grid (32 px) on login/register; `_PosePainter`, `_LivePosePainter`, `_GridPainter`.

### 3.4.9 Assets & platform packaging

**Declared assets** (`pubspec.yaml`, `uses-material-design`): `assets/images/cbum.png`, `croped-removebg-preview.png`, `de80cfdf-ffe0-4eb0-a227-2e711778c829.png`, `kling_20260926_VIDEO__5536_0.gif`. Files present in `assets/images/`. **Also `flutter_01.png`, root `DOCUMENTATION.md`, README.** **Referenced-but-not-shipped** (graceful fallbacks): `assets/images/store_banner.png`, `whey_pro_isolate.png`, `creatine_monohydrate.png`, `pre_workout_surge.png`, `bcaa_recovery.png`, `multivitamin.png`, `recovery_formula.png`. `cbum.png` is referenced (splash + dashboard workout card + workout preview); **`croped-removebg-preview.png`, `de80cfdf…png`, `kling…gif` are declared in `pubspec.yaml` but not referenced in `lib/`.** 
**Android:** `com.fitpro.fit_pro`, label `fit_pro`, `MainActivity`, `INTERNET`+`CAMERA`, `camera` feature not required, `usesCleartextTraffic`, `singleTop`, Kotlin 17, `android.useAndroidX`, release=debug signing, `kotlin.incremental=false`, Gradle wrapper + `local.properties`. 
**iOS:** `CFBundleDisplayName Fit Pro`, `NSCameraUsageDescription`, `NSAllowsArbitraryLoads`, portrait+landscape (app locks portrait at runtime), `UIApplicationSceneManifest`, no `Pods`. 
**Web:** `fit_pro`, standalone, portrait-primary, `#0175C2`, icons. **Desktop:** scaffolding; shared_preferences backends. **Plugins** (`.flutter-plugins-dependencies`): `camera_android_camerax 0.7.6+1`, `camera_avfoundation 0.11.1`, `camera_web 0.3.6`, `shared_preferences_*`, `path_provider_*`, `flutter_plugin_android_lifecycle 2.0.35`.
**Analyzer:** `flutter_lints`, exclude `build/android/ios/web/windows/macos/linux`. **`.metadata`:** Flutter stable `6b182d2c…`, project_type app, all platforms, unmanaged `lib/main.dart`, `ios …project.pbxproj`.

---

## 3.5 Implementation Details

### 3.5.1 Technology stack

| Layer | Technology | Version |
|---|---|---|
| Framework | Flutter (Material 3) | **3.47.1** stable (`.metadata` rev `6b182d2c…`; installed) |
| Language | Dart | **3.13.1** (`sdk ^3.12.2`, lock `>=3.12.2 <4.0.0`; Flutter `>=3.44.0`) |
| UI | flutter SDK, `cupertino_icons ^1.0.8` (lock 1.0.9; **unused**) | — |
| Localization | `flutter_localizations` (SDK), `intl` (transitive 0.20.3) | — |
| HTTP | `http ^1.6.0` | 1.6.0 |
| WebSocket | `web_socket_channel ^3.0.3` | 3.0.3 (+ `web_socket 1.0.1`, `stream_channel 2.1.4`) |
| Camera | `camera ^0.12.2` | 0.12.2 (+ CameraX 0.7.6+1 / AVFoundation 0.11.1 / web 0.3.6) |
| Image codec | `image ^4.12.0` | 4.12.0 |
| Persistence | `shared_preferences ^2.5.3` (lock **2.5.5**) | 2.5.5 |
| Splash | `animated_splash_screen ^1.3.0` (**declared, unused**) | 1.3.0 |
| Lints | `flutter_lints ^6.0.0` | 6.0.0 (+ `lints 6.1.0`) |
| Tests | `flutter_test`, `matcher`, `fake_async`, `test_api` … | SDK/bundled |
| Android | Kotlin, Java **17**, AGP, `minSdk=flutter.minSdkVersion`, `compileSdk=flutter.compileSdkVersion`, `ndkVersion=flutter.ndkVersion` | — |
| iOS | Swift, `LSRequiresIPhoneOS`, Scene manifest | — |

### 3.5.2 `main.dart` (implementation)

`Future<void> main() async { WidgetsFlutterBinding.ensureInitialized(); await ApiService.init(); await ApiService.detectBestBaseUrl(); await ApiService.ensureGuestSession(); await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]); runApp(const FitProApp()); }`. `FitProApp` `StatefulWidget`; `_locale`, `_themeMode=ThemeMode.dark`; `_changeLanguage`, `_toggleTheme`; `MaterialApp` home `SplashPage(onLocaleChanged, onThemeChanged)`. Light/dark `ColorScheme.fromSeed(seedColor 0xFF7CFF00, brightness…)`. `localeResolutionCallback`. App name `Fit Pro`.

### 3.5.3 `api_service.dart` (implementation; ~944 lines)

Fully detailed in §3.4.5. Constants: `_prefs*` keys; `_legacyGuestUserId='guest-demo'`; `guestUserId='00000000-0000-0000-0000-000000000001'`. `_readInt` (num→round; parse int; fallback); `_asString`. `_recommendInFlight`. `print` (not `debugPrint`) for `[MODEL RESPONSE]`, `[Plan]`, with `// ignore: avoid_print`. `_runRecommendation` caches `Map<String,dynamic>.from(result.data as Map)`. `_goalToModel`. `ensurePlan` full logic. `fetchExercises`. CV prefs. `clearSession`. `_get`/`_post`. `_httpMessage`. `_detailMessage`. `_defaultBaseUrl`. `baseUrl`/`websocketBaseUrl`. `liveSocketUrl`/`liveSocketUrlFor`. `showServerSettingsDialog` (hard-coded English UI). `testConnection`. `signup`/`login`/`completeOnboarding`. `saveSession`. `savePlan`/`cachedPlan`. `saveProfile`/`cachedProfile`. `markOnboardingComplete`/`isOnboardingComplete`. `saveLastCvResult`/`lastCvResult`. `saveCvCameraDirection`/`cachedCvCameraDirection`.

### 3.5.4 `fitness_plan.dart` (implementation; ~885 lines)

Fully detailed in §3.4.4. Global helpers `_text`, `_number`, `_firstString`, `_firstNum`, `_firstBool`, `_unwrap`, `_looksLikePlan`, `_nestedMap`. `debugPrint('[Plan] parsed model output — …')`. `_prettyName`. `defaultExercises`. `exercisesFallbackTitle`.

### 3.5.5 Page-by-page implementation

- **`splash_page.dart` (689 ln):** `SplashPage` `StatelessWidget`; `neonGreen 0xFF7CFF00`; `_LanguageSwitcher`, `_LanguageItem`; `_getTextDirection/_getTextAlign`; full-bleed `cbum.png`; radial+linear gradients; `Get Started` logic; backend settings; **no `animated_splash_screen` usage**.
- **`user_info.dart` (1370 ln):** `_UserInfoPageState`; `_currentStep`; `_height/_weight/_age/_gender/_goal/_isSaving`; `_loadSavedAnswers`; `_finishOnboarding`; `_buildProgress`, `_buildBodyStep`, `_buildSliderCard`, `_buildGenderStep`, `_buildGenderCard`, `_buildGoalStep`, `_buildGoalCard`, `_buildContinueButton`; `neonGreen 0xFF72FF00`.
- **`model_inputs_page.dart` (661 ln):** `_trainingDays/_mealsPerDay/_fitnessLevel`, budget controllers, `_isSaving/_loaded`, `_loadSavedInputs`, `_readInt`, `_saveAndGenerate`, `_buildStepCard`, `_buildLevelCard`, `_buildBudgetCard`, `_buildSaveButton`.
- **`dashboard_page.dart` (2403 ln):** `_selectedIndex`, `_waterCups=6/_totalCups=8`, `_userName='Athlete'`, `_plan`, `_isRefreshingPlan`; `_loadUser`, `_loadPlan`, `_macroProgress`, `_refreshPlan`, `_openWorkoutPage`, `_openNutritionPage`, `_openEditData`, `_openModelInputs`, `_openAICoachPage`, `_openStorePage`, `_logout`; `_CaloriesCard`, `_CalorieRow`, `_MacroCard`, `_ModelDetailsCard`, `_WorkoutCard`, `_WaterCard`, `_AICoachCard`, `_BottomNavigation`.
- **`nutrition_page.dart` (1384 ln):** `_selectedIndex=2`, `_plan`, `_loadPlan`; `_DailyTargetCard`, `_NutritionMacroCard`, `_MealItem`, `_NutritionBottomNavigation`; `progress()` clamp; `slots`.
- **`workout_page.dart` (1703 ln):** `neonGreen`, `openWorkoutPage`; `_selectedExercise/_isPlaying`, `_exercises`, `_exerciseSource`, `_lastResult`; `_loadExercises`, `_loadLastResult`, `_selectExercise`, `_previousExercise`, `_nextExercise`, `_openDashboard`, `_openNutrition`, `_openLiveTracking`; `_WorkoutPreview`, `_PosePainter`, `_TopBadge`, `_ControlButton`, `_ExerciseQueueItem`, `_WorkoutBottomNavigation`.
- **`live_workout_page.dart` (1121 ln):** `pickCameraDescription`, `cvFrameTransform`, `_LiveWorkoutPageState` (full CV; §3.4.6); `_RoundIconButton`, `_CameraChoiceButton`, `_StatCard`, `_LivePosePainter`; constants `_frame*`, `_lastFrameSent`, throttle `220 ms`, JPEG `62`, `ResolutionPreset.medium`, `portraitUp` app-wide.
- **`ai_coach_page.dart` (909 ln):** `_AICoachPageState`, `_messages`, `_sendMessage`, `_replyTo`, `_currentTime`, `_scrollToBottom`, `_AIHeader`, `_ChatMessage`, `_ChatBubble`, `_MessageInput`, `_messageDirection`.
- **`store_page.dart` (1870 ln):** `_selectedIndex=3`, `_searchController`, `_selectedCategory`, `_categoriesEnglish/Arabic`, `_products` (6 `_StoreProduct`), `_filteredProducts`, `_openDashboardPage/_openWorkoutPage/_openNutritionPage`, `_PremiumBanner`, `_ProductGrid`, `_ProductCard`, `_EmptyStore`, `_StoreProduct`, `_arabicBadge`, `_StoreBottomNavigation`.
- **`login_page.dart` (1417 ln):** `_obscurePassword`, controllers, `_isSubmitting`, `_errorMessage`, `_signIn`, `_openServerSettings`, `_inputDecoration`, `_FieldTitle`, `_FitProLogo`, `_SocialButton`, `_GoogleIcon`, `_GridBackground`, `_GridPainter`, `_getTextDirection/_getTextAlign`, `neonGreen 0xFF72FF00`, `SystemChrome.setSystemUIOverlayStyle`.
- **`register_page.dart` (1133 ln):** `_formKey`, 5 controllers, obscure×2, `_isSubmitting`, `_errorMessage`, validators, `_submit`, `_openLogin`, `_buildField`, `_inputDecoration`, `_FieldTitle`, `_FitProLogo`, `_GridBackground`, `_GridPainter`, `_getTextDirection/_getTextAlign`.
- **`app_translation.dart` (614 ln):** `AppLocalizations`, `AppLocalizationsDelegate`, `supportedLocales`, `of`, `isArabic`, `shouldReload=false`, keys (Appendix B).

### 3.5.6 Onboarding & persistence merge rules

`UserInfoPage` and `ModelInputsPage` **read-modify-write** `onboarding_profile` preserving unknown/extra keys; `activity_level` forced `active`; currency uppercase; defaults on read; `_readInt`. `onboarding_complete` set only by `ModelInputsPage`/`markOnboardingComplete`/`saveSession(needs_onboarding)`. 

### 3.5.7 Backend integration & value mapping (implementation)

Fully detailed in §3.3.1 FR-11/12/16 and §3.4.4. **Request** `jsonEncode`, no `user_id` default on client (always `userId ?? guestUserId`). **Response** tolerant. **`[MODEL RESPONSE]`.** `ensurePlan`. `generateRecommendation`. `generateNutritionPlan`. `chat`. Auth methods. 

### 3.5.8 Localization implementation

Custom `AppLocalizations`; `_isArabic`/`isArabic`; **many strings are still hard-coded inline bilingual** (`isArabic ? '…' : '…'`) in pages incl. onboarding, dashboard, nutrition, workout, live CV, AI coach partly, store, model inputs; translated subset via `AppLocalizations` on splash/login/register; server-settings dialog + SnackBars + AI-coach status + some strings **English-only**; `_messageDirection` auto-RTL; Arabic product/meal/food names from backend; `supportedLocales` en/ar; fallback `en`.

### 3.5.9 Theming implementation

`main.dart` Material3 dark-first; per-page `isDark` color sets; neon green; no custom `ThemeExtension`; no fonts bundled; `withValues(alpha:…)`; `AnimatedContainer`; `CircularProgressIndicator`; `LinearProgressIndicator`; `FractionallySizedBox`.

### 3.5.10 Build & run (implementation)

```powershell
cd D:\Mobile-App-main
flutter pub get
flutter run
flutter run --dart-define=API_BASE_URL=http://192.168.1.3:8000     # real device / emulator
flutter run --dart-define=EXERCISES_PATH=/api/v1/exercises         # optional catalogue override
flutter analyze
flutter test
```
Backend: `uvicorn app.main:app --host 0.0.0.0 --port 8000` (+ `GET /health`). Android emulator `10.0.2.2`, real phone LAN IP; `usesCleartextTraffic`. **Hot Restart** recommended after changes. `flutter clean`. (Existing `DOCUMENTATION.md` §3 lists the concrete backend venv command.)

### 3.5.11 Known limitations / placeholders (verified; honesty)

- **Auth disabled**; guest UUID; login/register present but not enforced; `Forgot Password`, **Google/Apple** no-ops; `completeOnboarding` unused; no `Authorization` header; release uses **debug signing**.
- **Store** fully static; no cart/checkout; **missing product/banner images** (fallbacks); "AI-curated" label is marketing; prices hard-coded `$`.
- **Water** local-only, resets to 6, static `1.8L/3L`; **Profile** no-op; `_isPlaying` cosmetic; workout preview **hard-coded `7/10`,`92`,`AI DETECTION ON`, static pose**; **AI Coach** seeded demo messages, no persistence, `Powered by GPT-4` static label while actually calling `/api/v1/ai/chat`.
- **Nutrition** static date; cycling time slots; `image` unused (`''`); hard-coded `Cost … EGP` label regardless of `currency`; `progress` `profile` no-op; Nutrition page `_selectedIndex` profile no-op; **Workout** Store/Profile no-op; `openWorkoutPage` pushes (not replacement); fake `_PosePainter`.
- **AI fallback** `Got it!…`; error strings partly English; **`animated_splash_screen`**, **`page_transition`** (transitive in lock), **`cupertino_icons`** unused.
- **No internet retry policy** beyond one shot; no pagination; `print` in production code (`[MODEL RESPONSE]`, `[Plan]`); verbose logs.
- **`clearSession`** doesn't clear `onboarding_profile`/CV/base-url (by design); guest recreated.
- App **portrait-only**; CV needs physical camera; web camera support depends on browser; `kIsWeb`.
- No Git; no CI; no secrets management; `NSAllowsArbitraryLoads`/`usesCleartextTraffic` for dev HTTP.

---

## 3.6 Testing Strategy

### 3.6.1 Framework & tooling

**`flutter_test`** (SDK); **`flutter analyze`** (`flutter_lints`); **`flutter test`**. No separate integration/E2E/golden tests; no CI config; no coverage gate. `TestWidgetsFlutterBinding.ensureInitialized()`. `package:fit_pro/…` imports. 

**Commands (re-run for this document):**
```text
flutter analyze   → No issues found! (7.4s)
flutter test      → +17 … All tests passed!
```
(also reproduces `[API]`, `[MODEL RESPONSE]`, `[Plan]`, `[CV]` logs.)

### 3.6.2 Test architecture

- **Unit tests** for pure logic & API: `model_and_cv_test.dart`.
- **Widget tests** for UI/data binding: `plan_display_test.dart`, `widget_test.dart`, `workout_overflow_test.dart`.
- **Real network capture:** local `HttpServer.bind(InternetAddress.loopbackIPv4, 0)` returning JSON; `ApiService.setBaseUrl('http://127.0.0.1:PORT')`; `utf8.decoder.bind(request).join()`; capture **payloads/counts/paths**; `requests` list; `postCount`. 
- **`_RealHttpOverrides extends HttpOverrides {}`** to undo `flutter_test`'s blocked HTTP. 
- **`SharedPreferences.setMockInitialValues({...})`** incl. cached `recommendation_plan`, `onboarding_profile`. 
- **CV pure-function tests** (no hardware): `pickCameraDescription`, `cvFrameTransform`, camera-direction persistence; widget test pumps `LiveWorkoutPage` without camera channels (`tester.takeException()==null`). 
- **Layout test:** `tester.binding.setSurfaceSize(Size(360,640))`, `pumpAndSettle`, `find.textContaining`, `tester.takeException()==null`, `addTearDown`. 
- **Real-shape fixture:** `backendPlan` mirroring actual `/rec/recommend` output in `plan_display_test.dart`.

### 3.6.3 Test inventory (17/17)

**`test/model_and_cv_test.dart`** (11 tests):
1. onboarding measurements are posted to the recommendation model — exact payload `user_id,height,weight,sex,age,fitness_level,goal,meals_per_day,training_days,minimum_budget,maximum_budget,currency`; `sex=male`, `goal=bulking`, `fitness_level=beginner`, `training_days=3`, `meals_per_day=4`, `minimum_budget=0`, `maximum_budget=200`, `currency=EGP`, `success`.
2. extra plan inputs are posted — `fitness_level=intermediate`, `training_days=5`, `meals_per_day=6`, `minimum_budget=40`, `maximum_budget=120`, `currency=SAR`, `sex=female`, `goal=bulking`.
3. exercise catalogue is fetched from `/api/v1/live/info` — path, `supported_exercises` 8 keys, `BICEP_CURL`…`PLANK`, parse 8, `cvExercise`.
4. force refresh calls the model even when only an old cache exists — `recommendation_plan` seeded; `ensurePlan(force:true)`; `postCount==1`; new `target_calories=2450`; `[Plan] no saved answers found…`.
5. ensurePlan forwards saved model inputs from SharedPreferences — `training_days=5,meals_per_day=6,fitness_level=advanced,minimum_budget=50,maximum_budget=150,currency=SAR`, female 31/60/165.
6. live CV socket URL points at the tracking endpoint — `liveSocketUrl == ws://192.168.1.20:8000/api/v1/live/ws/track`.
7. auto-detects a reachable backend URL — `setBaseUrl('')`, `detectBestBaseUrl(candidates:[…])`, `baseUrl` updated; `GET /health`.
8. CV camera picker prefers the requested lens and falls back safely — `pickCameraDescription` front/back; `null` when missing; `null` empty; `sensorOrientation 90/270`.
9. CV frames are rotated upright and mirrored for the front lens — `cvFrameTransform` back `(90,false)`, front `(270,true)`, null `(0,false)`.
10. CV camera direction is remembered between visits — `cachedCvCameraDirection` null→front→back; `saveCvCameraDirection`.
11. (widget) live CV screen exposes front and back camera choices — `Back`/`Front`; no exception.

**`test/plan_display_test.dart`** (4):
1. plan parser reads the real backend response keys — full `backendPlan`; `caloriesTarget=2450`, `proteinG=160,carbsG=240,fatG=65`, `bmi=25.1,bmr=1700,tdee=2635`, `actualCalories=2430`, `workoutTitle='Day 1 — Upper'`, `splitType='Strength A'`, `progressionAction=INCREASE_LOAD,confidence=0.87`, `modelType='Random Forest Classifier'`, `meals=2`, `nutritionMeals=2`, `meal_calories=620.5`, food `Rolled Oats`, `description(true)` contains `شوفان`, `exercises=2`, `cvExercise PUSH_UP/SQUAT`, `sets='4 sets × 8-10 reps · 90s rest'`, `arabicName`.
2. (widget) dashboard shows the values returned by the model — cached `recommendation_plan`, `auth_full_name`; `AI plan ready`, `2450`, `160g/240g/65g`, `Strength A`, `2 exercises`, `BMR 1700`, `TDEE 2635`, `Random Forest Classifier`, `INCREASE_LOAD`.
3. (widget) user info pre-fills answers saved in SharedPreferences — `168/62/31`.
4. (widget) model inputs pre-fill days, meals and budget — `5 days/week`, `6 meals`, `SAR`, controllers `40`,`120`,`SAR`.

**`test/workout_overflow_test.dart`** (1): no overflow on **360×640** with long EN+AR names; `cv_exercise=SHOULDER_PRESS/PUSH_UP`; `SHOULDER_PRESS` found; `takeException==null`.

**`test/widget_test.dart`** (1): `FitProApp` builds; `pumpAndSettle`; `find.text('FIT PRO')` one widget.

**Verified output:** `flutter test → All tests passed!` (17). 

### 3.6.4 What is tested vs not

**Covered:** exact outbound model payload; extra inputs; sex/goal mapping; in-flight not double… (implicitly); cache; force refresh; saved-inputs forwarding; nutrition fallback **not in tests** (code); catalogue; WS URL; auto-detect; CV lens pick/fallback; frame transform; camera persistence; parser real-shape + aliases… (subset); dashboard binding; onboarding prefill; model-inputs prefill; **no overflow**; app smoke.
**Not covered:** real backend calls (mocked); actual camera frames/YUV conversion numeric output (only transform); skeleton painting; socket message full parse (subset); login/register/store/AI-coach pages; persistence across restarts (mock); localization AR snapshots; golden images; `generateNutritionPlan` network test; `clearSession`. **Quality bar:** analyzer clean; `// ignore` only for `avoid_print`.

### 3.6.5 Testing strategy narrative

1. **Contract tests** against a capture server prove the app sends exactly the model's inputs and accepts real output.
2. **Parser tests** with a real backend-shaped fixture + tolerant aliases prove no crashes on schema drift.
3. **Widget tests** prove data flows to pixels & onboarding prefill.
4. **Responsive test** proves no overflow on the smallest supported screen.
5. **CV pure-function tests** prove correct lens choice, rotation, mirror, persistence without hardware.
6. **Smoke test** proves app boots.
7. **Static analysis** enforces lints. 
CV-related `DOCUMENTATION.md` says tests confirm `cvFrameTransform` values; existing repo claims **17/17** matching this run.

---

## 3.7 Data Collection and Analysis

### 3.7.1 Data sources

1. **User-provided onboarding data** (entered in app; validated; `UserInfoPage` + `ModelInputsPage`): `age`, `gender`, `weight_kg`, `height_cm`, `goal`, `activity_level='active'`, `user_id`, plus `fitness_level`, `training_days`, `meals_per_day`, `minimum_budget`, `maximum_budget`, `currency`. No medical data is collected by this client (backend `/auth/onboarding` supports `medical_conditions`/`equipment_available` but app passes empty/`None`; **not called**).
2. **Derived model outputs** (from backend; stored; displayed): `assessment` (BMI, BMI category backend, BMR Mifflin-St Jeor, TDEE, activity multiplier, target calories, macros, fitness level, training days), `nutrition` (meals/foods, macros, actuals, budget, warnings, cost, `budget_feasible`, deviations backend, `repetition_metadata`, `diversity_score` backend), `workout` (`split_type`, `days`, warmup, exercises incl. Arabic names, equipment, muscles, sets/reps/rest, roles, fallbacks, coverage backend, `training_days`, `fitness_level`, `goal`), `adaptation` (backend; **not read by app**), `progression` (Random Forest; `action`,`confidence`,`probabilities`,`safety_override`,`explanation`,`model_version`,`fallback_used`… app reads action+confidence), `metadata` (`model_type='Random Forest Classifier'`, `model_used`, `fallback_used`, `safety_override`, `pipeline`, `phase_versions`, `timestamp`; app reads `model_type`), `warnings`. App renders only a subset; `FitnessPlan.raw` keeps everything.
3. **Computer-vision data**: camera frames (`CameraImage`, YUV420/BGRA8888/JPEG), processed JPEGs; backend returns `person_detected`,`body_visible`,`reps`,`form_score`,`average_form_score`,`form_feedback`,`tips`,`angles`,`phase`,`progress`,`active_side`,`orientation`,`exercise`,`frame_width`,`frame_height`,`landmarks[index,name,x,y,z,visibility,x_px,y_px]`,`connections`,`pose_connections`,`landmark_count`,`error`; app uses subset; **`last_cv_result` `{exercise,reps,form_score,progress,saved_at}`** persisted. Camera choice `front|back` persisted. **No frames/images are stored by the app**; frames sent live; no video upload by app.
4. **Backend datasets** (context; backend is source of truth): Egyptian food DB (`arabic_name`,`english_name`,`serving`,`calories`,`protein_g`,`carbs_g`,`fat_g`,`price`,`category`,`food_group`,…), exercise catalog (`exercise_id`,`exercise_name_ar`,`equipment`,`primary_muscles`,…, `ExerciseType` 8), warmup dataset, Supabase PostgreSQL schema (`profiles`,`workouts`,`generated_plans`,`food/weight logs`, RLS; `supabase_schema.sql`, migrations) — **app reads only API JSON**; backend ML (Random Forest; synthetic dataset; `MLTrainingResponse/MLMetrics…`; `ProgressionAction`s) is transparent to the app.
5. **Local app state** (`SharedPreferences`; Appendix A): no analytics; `api_base_url`, `auth_*`, `onboarding_*`, `recommendation_plan`, `last_cv_result`, `cv_camera_direction`.
6. **AI Coach** messages: user text → `/api/v1/ai/chat`; response `response`; not persisted locally.
7. **No human-subject research data** collected by this study; app has no data-collection consent flow; development-time evidence = code, tests, runs, `DOCUMENTATION.md`, `Smart_Fitness_Presentation.pdf` (backend architecture), build artifacts, terminal logs.

### 3.7.2 Local persistence model (SharedPreferences)

JSON-encoded `onboarding_profile`, `recommendation_plan`, `last_cv_result`; strings `api_base_url`, `auth_*`, `cv_camera_direction`; bool `onboarding_complete`. `init()` once; async; `jsonDecode` guarded; `jsonEncode`. **Merge** preserve. **Reset** `clearSession`. No database in client; no secure storage; no encryption. **Plan cache invalidation:** only `force` or `clearSession`; stale allowed on failure. **Camera pref persists.**

### 3.7.3 `ensurePlan` cache & fallback decision table (verified)

```text
cached!=null && !force            → return cached
cached==null && !force && profile==null → return null
cached==null (or force) && profile present  → call model
no profile && force               → call model with DEMO profile
model success                     → savePlan; return data
model fail && force && cached!=null → return cached
model fail (rec) → try generateNutritionPlan → savePlan; else null/(cached on force)
`_recommendInFlight` shares concurrent calls
```

### 3.7.4 Quantitative analysis (calculations in app)

- **Calorie progress:** `actual/target` clamped `0..1`; **0/fallback** when actual≤0 or target≤0 (dashboard fallback **0.73**; nutrition **0**; macros fallbacks dashboard 0.62/0.68/0.55; `_macroProgress`).
- **% reached** `(progress*100).round()`. **Budget** `budgetFeasible` + `actualDailyCost`; `OK/HIGH`; `progress 1|0.6`.
- **Confidence** `confidence*100 round %`. **Macros** `round()` + `g`; **BMI** `toStringAsFixed(1)`. **kcal** `round`.
- **CV:** `form_score.toStringAsFixed(0)`; `progress/100 clamp`; reps int; `progress_pct`; skeleton `BoxFit.cover`, scale `max(w/sw,h/sh)`, center offsets; `visibility≥0.25`; normalized `x≤1→*source`. `_LivePosePainter`. **saved_at ISO8601.**
- **Form score / reps** displayed; `_formScore` default 0. 
- Backend computes BMI/BMR/TDEE/calories/macros/nutrition totals/cost/budget/deviations/CV angles/rep counting/form score; app does **not** recompute health metrics.

### 3.7.5 Logging & observability (data emitted)

`debugPrint` + `print` (stdout; `// ignore: avoid_print`): `[API] -> POST/GET`, `[API] body`, `[API] <-`, `[API] !! TIMEOUT/ERROR`, `[API] auto-selected…`, `[API] no reachable…`, `[API] recommend already running…`, `[API] model response cached`, `[Plan] FORCE REFRESH…`, `[Plan] no cache…`, `[Plan] no saved answers…`, `[Plan] cached model response`, `[Plan] parsed model output`, `[Plan] model response cached`, `[Plan] could not cache…`, `[MODEL RESPONSE] <raw>`, `[CV] camera…`, `[CV] connecting…`, `[CV] WebSocket connected`, `[CV] frame result #…`, `[CV] sent frame #…`, `[Exercises] loaded…`, `[Onboarding] …`, `[Dashboard] refresh…`, `[Model] …`. **No secrets logged; no remote analytics; no crash reporting.**

### 3.7.6 Data lifecycle & privacy

Input → local merge-save → sent only to configured backend for `/rec/recommend`, `/nutrition/generate-plan`, `/ai/chat`, auth; cached locally; CV frames sent live (not stored); user can edit/force-refresh; `clearSession` on logout; no export; no cloud sync by app; backend persistence (Supabase) is server-side. Privacy posture documented honestly incl. dev `cleartext`/`NSAllowsArbitraryLoads`, unused-token storage, static guest id, no encryption. 

---

## Appendix A — SharedPreferences key reference (complete)

| Key | Type | Written by | Read by | Notes |
|---|---|---|---|---|
| `api_base_url` | String | `setBaseUrl`, `init` | `baseUrl`, `init` | trailing `/` stripped; empty→remove→default; persists across `clearSession` |
| `auth_user_id` | String | `ensureGuestSession`, `saveSession`, `clearSession(remove)` | `userId`, onboarding | default `00000000-0000-0000-0000-000000000001`; migrates `guest-demo` |
| `auth_full_name` | String | `ensureGuestSession`, `saveSession` | `fullName`, dashboard | default `Guest Athlete` |
| `auth_email` | String | `saveSession` | `session` | cleared on `clearSession` |
| `auth_username` | String | `saveSession` | `session` | cleared |
| `auth_phone` | String | `saveSession` | `session` | cleared |
| `auth_access_token` | String | `saveSession` | `session` | stored, **not sent**; cleared |
| `auth_refresh_token` | String | `saveSession` | — | stored, **not used**; cleared |
| `onboarding_complete` | bool | `markOnboardingComplete`, `saveSession`, removed by `clearSession` | `isOnboardingComplete`, Splash | default false |
| `onboarding_profile` | String(JSON) | `saveProfile`, `UserInfoPage`, `ModelInputsPage` | `cachedProfile`, `ensurePlan`, prefills | merge-preserve; **not** cleared by `clearSession` |
| `recommendation_plan` | String(JSON) | `savePlan`, `_runRecommendation`, `ensurePlan` | `cachedPlan`, `ensurePlan`, pages | the `data` object; removed by `clearSession` |
| `last_cv_result` | String(JSON) | `saveLastCvResult` | `lastCvResult`, WorkoutPage | `{exercise,reps,form_score,progress,saved_at}`; not cleared |
| `cv_camera_direction` | String `front|back` | `saveCvCameraDirection` | `cachedCvCameraDirection`, LiveWorkoutPage | default back; not cleared |

**`onboarding_profile` schema (full, after both screens):** `user_id, age:int, gender:'Male'|'Female', weight_kg:double, height_cm:double, goal, activity_level:'active', fitness_level:'beginner'|'intermediate'|'advanced', training_days:int, meals_per_day:int, minimum_budget:int, maximum_budget:int, currency` + any extra preserved keys.

## Appendix B — `AppLocalizations` keys (complete; en/ar)

`aiPowered, mainTitle, description, startJourney, getStarted, alreadyHaveAccount, signIn, welcomeBack, loginDescription, email, enterEmail, password, enterPassword, forgotPassword, login, or, continueWithGoogle, continueWithApple, dontHaveAccount, signUp, createAccountTitle, registerDescription, username, enterUsername, phone, enterPhone, confirmPassword, enterConfirmPassword, requiredField, invalidEmail, invalidPhone, passwordTooShort, passwordsDoNotMatch`. **Note:** many user-visible strings are inline bilingual or English-only (not routed through this list).

## Appendix C — Backend API contract used (exact)

**`POST /api/v1/rec/recommend`** `StandardResponse[RecommendationResponse]`. Request `RecommendationRequest`: `user_id*(min1,default demo_user)`, `height*1–300`, `weight*1–500`, `sex*male|female`, `age*1–120`, `fitness_level*beginner|intermediate|advanced`, `goal*bulking|maintenance|cutting`, `meals_per_day 3–6(def4)`, `training_days*2–5`, `minimum_budget≥0(def0)`, `maximum_budget≥0(def200)+≥min`, `currency(def EGP)`, optional `feedback_history`, `progression_input`, `workout_structure(standard|anchored_7_8)`. **Aliases:** `height_cm→height`, `weight_kg→weight`, `meal_frequency→meals_per_day`, `distribution_mode→workout_structure`. **App sends only the core keys.** `goal`: `bulking +12% / maintenance 0 / cutting −20%`. **This app** → `POST {…}`; prints body; 120 s.
**Response `data`:** `assessment`, `nutrition`, `workout`(AdaptedWorkoutPlan), `adaptation`, `progression`, `warnings`, `metadata`. App parses subset (§3.4.4).
**`GET /api/v1/live/info`:** `success,protocol:'WebSocket',websocket_url,supported_exercises[8],image_endpoint,request,response_fields,landmark_fields,message`.
**`WS /api/v1/live/ws/track/{exercise_name}`:** send base64 JPEG/PNG text (or binary); receive JSON per frame (`error` e.g. `Empty frame`; `close 1008` unknown exercise); `ExerciseType` names. App sends base64 JPEG @≤~4.5 fps after throttle; uppercase key.
**`POST /api/v1/nutrition/generate-plan`:** `{weight_kg,height_cm,age,gender,activity_level}`; `StandardResponse`; fallback. 
**`POST /api/v1/ai/chat`:** `{query}`; read `data.response`. 
**`POST /api/v1/auth/login`** `{email,password}`; **`/signup`** `{full_name,username,email,phone,password}`; **`/onboarding`** `{user_id,full_name,age,gender,weight_kg,height_cm,activity_level,fitness_goal,medical_conditions,equipment_available}`. 
**`GET /health`.** 
**Backend-only (not called by app):** `/api/v1/auth/*`, `/api/v1/workouts/*`, `/api/v1/nutrition/*`, `/api/v1/ai/*`, `/api/v1/rec/feedback/*`, `/rec/preferences/*`, `/rec/workout/adapt`, `/rec/workout/set-progression`, `/rec/ml/*`, `/rec/nutrition/replace*`, `/live/analyze-frame`, `/live/persist`, etc.
**`StandardResponse`:** `{success,message,data,error}`; app tolerant; **wrapped or raw**.

## Appendix D — File inventory (project root `D:\Mobile-App-main`)

```text
lib/main.dart
lib/app_translation.dart
lib/services/api_service.dart
lib/services/fitness_plan.dart
lib/pages/splash_page.dart
lib/pages/user_info.dart
lib/pages/model_inputs_page.dart
lib/pages/dashboard_page.dart
lib/pages/nutrition_page.dart
lib/pages/workout_page.dart
lib/pages/live_workout_page.dart
lib/pages/ai_coach_page.dart
lib/pages/store_page.dart
lib/pages/login_page.dart
lib/pages/register_page.dart
test/model_and_cv_test.dart
test/plan_display_test.dart
test/workout_overflow_test.dart
test/widget_test.dart
pubspec.yaml / pubspec.lock
analysis_options.yaml / devtools_options.yaml / .metadata / .gitignore
README.md / DOCUMENTATION.md / CHAPTER_3_METHODOLOGY.md
assets/images/{cbum.png,croped-removebg-preview.png,de80cfdf-….png,kling_20260926_VIDEO__5536_0.gif}
flutter_01.png
android/** (manifest, kts, kotlin, gradle, icons)   ios/**   web/**   windows/**   macos/**   linux/**
android/local.properties
```

## Appendix E — Store catalogue (hard-coded; complete)

| Name | Arabic | Brand | Price | Rating (reviews) | Category | Badge |
|---|---|---|---|---|---|---|
| Whey Pro Isolate | واي برو إيزوليت | Optimum Nutrition | $54.99 | 4.8 (2,341) | Protein | BEST SELLER |
| Creatine Monohydrate | كرياتين مونوهيدرات | Bulk Supplements | $29.99 | 4.9 (1,892) | Creatine | TOP RATED |
| Pre-Workout Surge | بري ورك آوت سيرج | C4 Performance | $39.99 | 4.7 (987) | Pre-Workout | NEW |
| BCAA Recovery | BCAA للاستشفاء | MuscleTech | $34.99 | 4.6 (756) | Recovery | — |
| Daily Multivitamin | مولتي فيتامين يومي | FitPro Nutrition | $24.99 | 4.8 (641) | Vitamins | POPULAR |
| Recovery Formula | تركيبة الاستشفاء | FitPro Labs | $44.99 | 4.7 (512) | Recovery | — |

## Appendix F — Glossary

**BMI** Body Mass Index · **BMR** Basal Metabolic Rate (Mifflin-St Jeor) · **TDEE** Total Daily Energy Expenditure · **Macros** protein/carbs/fat · **kcal** kilocalories · **EGP** Egyptian Pound (default currency) · **CV** Computer Vision · **WS** WebSocket · **RTL/LTR** text direction · **Progression** `INCREASE_LOAD/INCREASE_REPS/MAINTAIN/DELOAD` · **Random Forest Classifier** backend `model_type` · **Guest** `guestUserId` · **Hot Restart** · **SharedPreferences** local key-value store · **CV key** `BICEP_CURL,SQUAT,LUNGE,PUSH_UP,SUPERMAN,SHOULDER_PRESS,DIPS,PLANK`.

---

### Summary (3.1→3.7)

**3.1** Applied DSR; verified artifact; no PII; scope incl. 11 pages/2 services; honest list of unimplemented placeholders. **3.2** Iterative-incremental + agile verify; SDLC mapped; backend Phase-1→6 + live-CV pipeline. **3.3** FR-01→29 + NFRs + constraints; exact backend contract; value mapping; clamping. **3.4** Layered architecture; data flow; complete `FitnessPlan`; `ApiService`; CV pipeline; navigation; theming; packaging; persistence. **3.5** Stack + versions; `main`; services; page-by-page; localization; theming; build/run; honest limitations. **3.6** `flutter_test` + analyze; contract tests on real capture server; widget/prefill; **overflow 360×640**; CV pure functions; **17/17 + clean analyze (verified)**; coverage gaps. **3.7** Sources (user input, model output, CV, backend DB, local prefs, no telemetry); `SharedPreferences` schema; `ensurePlan` cache table; exact analyses; full logging; lifecycle/privacy.
