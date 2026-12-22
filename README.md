# Forma AI (Flutter)

**AI-Powered Fitness, Nutrition & Real-Time Biomechanics Platform**
Graduation Project 2025–2026, supervised by **Dr. Nehal Tarek Hassan**.
Team: Ziad Hesham, Omar Ali Helmy, Mazen Ahmed, Mohamed Wael,
Abdelhamid Mohamed, Mohamed Walied Boraiy.

AI fitness graduation app: real sign-in, onboarding, model-generated
nutrition + workout plans, an AI Coach chatbot, and two training modes:

- **Home** — the 16 computer-vision exercises (backend catalogue with a
  verified bundled fallback), a tutorial video for each, and live AI camera
  tracking over WebSocket with voice coaching.
- **Gym** — the weekly schedule placed on real weekdays (Saturday-first,
  today highlighted, rest days explicit) with tutorial videos. No camera.

There is no guest mode and no store. Numbers on screen come from the
backend plan or the user's own input — never demo placeholders.

## Backend contract

| Flow | Endpoint |
|---|---|
| Sign up / sign in | `POST /api/v1/auth/signup`, `POST /api/v1/auth/login` |
| Onboarding (persist profile) | `POST /api/v1/auth/onboarding` |
| Fetch profile after sign-in | `GET /api/v1/auth/profile/{user_id}` |
| Exercise catalogue + videos | `GET /api/v1/live/exercises/info` (fallbacks: `/api/v1/live/info`, `/api/v1/live/exercises`) |
| Live CV tracking | `WS /api/v1/live/ws/track/{exercise}?user_id={id}&lang=ar\|en` (binary JPEG frames, ~480px, one frame in flight) |
| Post-workout report (Home + Gym) | `POST /api/v1/workouts/log` |
| Gym feedback / adaptation / safety | `POST /api/v1/rec/feedback/workout` (completion, RPE, difficulty, pain, liked) |
| ML progression (next session) | `POST /api/v1/rec/ml/predict` |
| Smart food swaps | `POST /api/v1/rec/nutrition/replace` |

Finishing a Home Vision session shows reps/hold, average form score and
the mistakes the camera saw. Finishing a Gym session asks completion,
RPE and feedback, then shows the backend adaptive action + safety status
and the ML progression prediction when the profile is complete. The AI
Coach is reachable from the centre tab and a floating button on every
main screen, and receives the signed-in profile, training location and
last Vision result as context.

Personal requests carry `Authorization: Bearer <JWT>`. Signing out clears
the session, profile, plan, training location, CV results, water counter
and chat session from the device.

## Server URL

Precedence: **in-app Server URL setting** (splash / login / profile /
AI Coach, persisted on device) → **`--dart-define=API_BASE_URL=...`** at
build time → placeholder `https://smart-fitness-backend.example.com`
until the live backend URL is known. No LAN/localhost default is shipped,
and Android cleartext HTTP is disabled (HTTPS/WSS only).

```bash
flutter run --dart-define=API_BASE_URL=https://your-backend.example.com
flutter build apk --release --dart-define=API_BASE_URL=https://your-backend.example.com
flutter build web --release --dart-define=API_BASE_URL=https://your-backend.example.com
```

## CI

`.github/workflows/build.yml` runs analyze + tests, then builds the Web
bundle and a release APK as artifacts, injecting `API_BASE_URL` from the
workflow input or the `API_BASE_URL` repository variable.
