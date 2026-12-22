# FORMA AI — التوثيق الكامل (من البداية للنهاية)

> آخر تحديث: 27 Nov 2026  
> المشروع: `D:\Mobile-App-main` (Flutter، اسم الحزمة `fit_pro`)  
> الباك إند: `C:\Users\ASUS\Downloads\smart-fitness-backend\smart-fitness-backend` (FastAPI)  
> الحالة: كل التغييرات محلية وغير مفروعة في Git (مفيش repo).

> **تنبيه (2026-12-23):** أجزاء الـ guest session والـ Store وعناوين LAN في الوثيقة دي تاريخية واتلغت. الحالة الحالية: تسجيل دخول حقيقي من Splash، مفيش Store، المدرب الذكي تاب/FAB، Home كاميرا AI وGym جدول أسبوعي، ورابط السيرفر من `--dart-define=API_BASE_URL` أو إعداد Server URL جوه التطبيق. المرجع الحالي هو `README.md`.

---

## 1) الهدف من الشغل كله

ربط تطبيق Flutter بمخرجات **نموذج التوصية الحقيقي** في الباك إند بدل الأرقام الثابتة، وتوزيع البيانات دي على كل الصفحات:

- الهوم يعرض السعرات والبروتين/الكربوهيدرات/الدهون من الموديل.
- صفحة النيوترشن تعرض الوجبات والأكل والميزانية والماكرو من `nutrition`.
- صفحة التمارين تعرض تمارين الموديل ومفاتيح الـ Computer Vision، وتفتح التتبّع المباشر.
- بيانات المستخدم تُحفظ في `SharedPreferences`، فما يتسألش عليها كل مرة، وله زرار يرجعه يعدّلها.
- الموديل يُستدعى بالقوة عند الضغط على زرار التحديث في الهوم.
- في التتبّع المباشر يقدر المستخدم يختار الكاميرا الأمامية أو الخلفية والاختيار يتحفظ.
- الاستجابة الخام مطبوعة في التيرمينال بالشكل:

```text
[MODEL RESPONSE] {"success":true,"data":{...}}
```

- Auth مقفول مؤقتًا، ويُستخدم مستخدم ضيف ثابت:

```text
00000000-0000-0000-0000-000000000001
```

---

## 2) المعمارية العامة

```text
┌──────────────────────────────────────────────────────────────┐
│                        Flutter App                           │
│                                                              │
│  SplashPage                                                  │
│      │                                                       │
│      ├─> UserInfoPage (الجسم / النوع / الهدف)                 │
│      │        │                                              │
│      │        └─> ModelInputsPage (أيام / وجبات / ميزانية)   │
│      │                 │                                     │
│      │                 └─> DashboardPage                     │
│      │                       ├─> NutritionPage               │
│      │                       ├─> WorkoutPage                 │
│      │                       │      └─> LiveWorkoutPage      │
│      │                       └─> AI / Store                  │
│                                                              │
│  Services:                                                   │
│    ApiService.dart      ── HTTP + WebSocket + SharedPrefs   │
│    fitness_plan.dart    ── تحويل JSON لموديلات UI           │
└──────────────┬───────────────────────────────┬───────────────┘
               │ REST                          │ WebSocket
               ▼                               ▼
┌──────────────────────────────────────────────────────────────┐
│                    FastAPI Backend :8000                     │
│  /health                                                     │
│  POST /api/v1/rec/recommend        (النموذج الكامل)          │
│  GET  /api/v1/live/info            (كتالوج التمارين)         │
│  WS   /api/v1/live/ws/track/{EXERCISE}  (CV لايف)            │
└──────────────────────────────────────────────────────────────┘
```

القاعدة: **الباك إند هو مصدر الحقيقة**. أي قيمة في الـ UI تجي من `data` بتاعة `/rec/recommend` أو من `/live/info`.

---

## 3) تشغيل النظام

### 3.1 الباك إند

المجلد الفعلي (فيه nested folder):

```powershell
cd C:\Users\ASUS\Downloads\smart-fitness-backend\smart-fitness-backend
.\venv_run\Scripts\python.exe -m uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

فحص سريع:

```powershell
curl http://localhost:8000/health
```

الـ router prefixes في `app/main.py`:

| Prefix | الملف |
|---|---|
| `/api/v1/auth` | `app/routers/auth.py` |
| `/api/v1/workouts` | `app/routers/workouts.py` |
| `/api/v1/live` | `app/routers/live_cv.py` |
| `/api/v1/nutrition` | `app/routers/nutrition.py` |
| `/api/v1/ai` | `app/routers/ai_assistant.py` |
| `/api/v1/rec` | `app/routers/recommendation.py` |

### 3.2 الفلتر

```powershell
cd D:\Mobile-App-main
flutter pub get
flutter run
```

لجهاز حقيقي (زي `STK-L21`) استخدم IP اللابتوب على نفس الشبكة:

```powershell
flutter run --dart-define=API_BASE_URL=http://192.168.1.3:8000
```

> `10.0.2.2:8000` يشتغل **فقط** في الإمولاتور. على الموبايل الحقيقي مفيش معنى له، حتى لو `curl localhost:8000` شغال على الكمبيوتر.

### 3.3 اختيار الـ URL تلقائيًا

في `lib/main.dart` عند الإقلاع:

```dart
await ApiService.init();
await ApiService.detectBestBaseUrl();
await ApiService.ensureGuestSession();
```

`detectBestBaseUrl()` يجرّب بالترتيب:

1. `API_BASE_URL` من `--dart-define`.
2. المحفوظ في `SharedPreferences` (`api_base_url`).
3. على Android: `http://10.0.2.2:8000` ثم `http://192.168.1.3:8000`.
4. على الديسكتوب: `http://127.0.0.1:8000`.

أول واحد يرد على `/health` بحالة 2xx يُختار في الذاكرة.

---

## 4) الـ API Contract

### 4.1 Endpoint الأساسي

```http
POST /api/v1/rec/recommend
Content-Type: application/json
```

المسار الكامل في الكود: `ApiService.generateRecommendation()`.  
الـ response_model في الباك إند:

```python
StandardResponse[RecommendationResponse]
```

يعني الشكل العام:

```json
{
  "success": true,
  "message": "Recommendation generated successfully.",
  "data": {
    "assessment": { ... },
    "nutrition": { ... },
    "workout": { ... },
    "progression": { ... },
    "metadata": { ... },
    "warnings": [ ... ]
  }
}
```

و`ApiService._post()` بيقبل كمان الـ raw JSON (بدون `data`)، عشان التوافق.

### 4.2 Request body (كل المدخلات)

مثال حقيقي بالقيم الافتراضية:

```json
{
  "user_id": "00000000-0000-0000-0000-000000000001",
  "height": 175.0,
  "weight": 75.0,
  "sex": "male",
  "age": 26,
  "fitness_level": "beginner",
  "goal": "bulking",
  "meals_per_day": 4,
  "training_days": 3,
  "minimum_budget": 0,
  "maximum_budget": 200,
  "currency": "EGP"
}
```

#### تحويل القيم من Flutter لمصطلحات الموديل

| القيمة في الـ UI | القيمة المرسلة |
|---|---|
| `Male` | `"sex": "male"` |
| `Female` | `"sex": "female"` |
| `Build Muscle` | `"goal": "bulking"` |
| `Lose Weight` | `"goal": "cutting"` |
| أي حاجة تانية | `"goal": "maintenance"` |
| `Beginner / Intermediate / Advanced` | زي ما هي lowercase |

#### قيود الباك إند (`RecommendationRequest`)

| الحقل | المدى المسموح |
|---|---|
| `height` | 1 – 300 سم |
| `weight` | 1 – 500 كجم |
| `age` | 1 – 120 سنة |
| `fitness_level` | `beginner`, `intermediate`, `advanced` |
| `goal` | `bulking`, `maintenance`, `cutting` |
| `meals_per_day` | 3 – 6 |
| `training_days` | 2 – 5 |
| `minimum_budget` / `maximum_budget` | >= 0 |

> شاشة `ModelInputsPage` و`ApiService.ensurePlan()` بيقصّوا القيم على المدى ده عشان ما يحصلش HTTP 422.

### 4.3 مثال مختصر للـ response

```json
{
  "success": true,
  "data": {
    "assessment": {
      "bmi": 25.1,
      "bmr_kcal": 1700.0,
      "tdee_kcal": 2635.0,
      "target_calories": 2554.09,
      "protein_g": 90.0,
      "carbs_g": 300.0,
      "fat_g": 70.0
    },
    "nutrition": {
      "target_calories": 2554.09,
      "target_protein_g": 90.0,
      "actual_protein_g": 88.0,
      "meals": [
        {
          "meal_name": "Breakfast",
          "meal_calories": 620.5,
          "meal_protein_g": 30.0,
          "foods": [
            {
              "food_name": "Rolled Oats",
              "food_name_arabic": "شوفان",
              "quantity": 1.5,
              "serving_unit": "100 g",
              "calories": 450.0,
              "protein_g": 15.0
            }
          ]
        }
      ],
      "actual_daily_cost": 145.0,
      "budget_feasible": true
    },
    "workout": {
      "split_type": "Upper/Lower",
      "days": [
        {
          "day_name": "Day 1",
          "exercises": [
            {
              "exercise_name": "Incline Dumbbell Press",
              "exercise_name_ar": "بريس دمبل مائل",
              "sets": 4,
              "reps": "8-10",
              "rest_seconds": 90,
              "cv_key": "PUSH_UP"
            }
          ]
        }
      ]
    },
    "progression": {
      "action": "INCREASE_LOAD",
      "confidence": 0.87
    },
    "metadata": {
      "model_type": "Random Forest Classifier"
    },
    "warnings": []
  }
}
```

عينة حقيقية اتسجّلت: `target_calories=2554.09`, `protein_g=90`, `days=3`, `exercises_day1=6`, `model=Random Forest Classifier`.

### 4.4 Endpoints التانية

| Endpoint | الاستخدام في التطبيق |
|---|---|
| `GET /health` | فحص توفر السيرفر واختيار الـ base URL |
| `GET /api/v1/live/info` | جلب `supported_exercises` لقائمة التمارين ومفاتيح CV |
| `WS /api/v1/live/ws/track/{EXERCISE}` | تتبّع التكرارات/جودة الأداء بالكاميرا |
| `POST /api/v1/nutrition/generate-plan` | fallback سريع لو الموديل الكامل فشل |

مفاتيح الـ CV المدعومة:

```text
BICEP_CURL, SQUAT, LUNGE, PUSH_UP, SUPERMAN, SHOULDER_PRESS, DIPS, PLANK
```

---

## 5) طبقة الخدمات (`lib/services`)

### 5.1 `api_service.dart`

المسؤول عن:

- إدارة الـ base URL والـ WebSocket URL.
- جلسة الضيف.
- كل طلبات HTTP.
- الحفظ/القراءة من `SharedPreferences`.
- منع تكرار طلب الموديل في نفس اللحظة.
- طباعة `[MODEL RESPONSE]`.

#### دوال مهمة

| الدالة | الوظيفة |
|---|---|
| `init()` | تحميل `api_base_url` من التخزين |
| `detectBestBaseUrl()` | تجربة العناوين واختيار أول واحد شغال |
| `setBaseUrl()` / `testConnection()` | من对话框 السيرفر في Splash |
| `ensureGuestSession()` | كتابة معرّف الضيف واسمه لو مش موجودين |
| `saveProfile()` / `cachedProfile()` | حفظ/قراءة كل إجابات onboarding |
| `markOnboardingComplete()` / `isOnboardingComplete()` | علم إن المستخدم خلص الإدخال |
| `savePlan()` / `cachedPlan()` | حفظ خطة الموديل كـ JSON |
| `ensurePlan({force})` | ترجع الخطة: من الكاش أو باستدعاء الموديل |
| `generateRecommendation(...)` | `POST /api/v1/rec/recommend` بالـ payload الكامل |
| `generateNutritionPlan(...)` | fallback |
| `fetchExercises()` | `GET /api/v1/live/info` |
| `liveSocketUrlFor(exercise)` | بناء رابط الـ WS بالاسم المشفّر |
| `saveLastCvResult()` / `lastCvResult()` | آخر نتيجة كاميرا |
| `saveCvCameraDirection()` / `cachedCvCameraDirection()` | تذكّر اختيار الكاميرا الأمامية/الخلفية |
| `clearSession()` | مسح الجلسة والخطة وعلم onboarding (بيحتفظ بـ `onboarding_profile`) |

#### منطق `ensurePlan(force:)`

```text
لو في كاش و force = false  → ارجع الكاش فورًا
لو مفيش كاش وفيه profile   → استدعي الموديل بالقيم المحفوظة
لو مفيش كاش ومفيش profile   → ارجع null (إلا لو force = true)
لو force = true             → استدعي الموديل دايمًا، حتى لو في كاش
لو السيرفر وقع و force=true → ارجع الكاش القديم عشان الـ UI مايفضاش فاضي
```

ولو في كاش قديم بدون `onboarding_profile`، بيستخدم قيم تجريبية عشان زرار التحديث يفضل يوصل للموديل:

```text
age=26, gender=Male, weight=75, height=175, goal=Build Muscle
+ القيم الافتراضية: training_days=3, meals_per_day=4,
  fitness_level=beginner, budget 0-200, EGP
```

#### منع التكرار

`_recommendInFlight` بيخلي كل caller يستنى نفس الـ Future لو الموديل شغال بالفعل، فما بتحصلش طلبات مزدوجة عند فتح أكتر من صفحة.

#### طباعة الموديل

داخل `_post()`:

```dart
if (path == '/api/v1/rec/recommend') {
  print('[MODEL RESPONSE] ${response.body}');
}
```

الـ `print` (مش `debugPrint`) عشان يظهر في stdout بتاع `flutter run`.

### 5.2 `fitness_plan.dart`

بيحوّل الـ JSON لـ 클اسات يقرأها الـ UI:

| الكلاس | بيقرأ إيه |
|---|---|
| `NutritionFood` | `food_name`, `food_name_arabic`, `quantity`, `serving_unit`, `calories`, `protein_g`, `carbs_g`, `fat_g`, `cost` |
| `NutritionMeal` | `meal_name`, `meal_calories`, `meal_*_g`, `foods[]` + `localizedName()` + `description()` |
| `ExerciseItem` | `exercise_name`, `exercise_name_ar`, `sets`, `reps`, `rest_seconds`, `cv_key` |
| `FitnessPlan` | كل الـ sections في الـ response |

حقول `FitnessPlan`:

```text
caloriesTarget, proteinG, carbsG, fatG
bmi, bmrKcal, tdeeKcal
actualCalories, actualProteinG, actualCarbsG, actualFatG
workoutTitle, splitType, trainingDays, workoutMinutes, workoutCalories
exercises
progressionAction, progressionConfidence, modelType
warnings, meals
nutritionMeals, nutritionWarnings, actualDailyCost, budgetFeasible
raw
```

#### `_unwrap()`

بيقبل الشكلين:

```json
{"success": true, "data": { ... }}
```

و:

```json
{ ... }
```

#### تحويل مفتاح الـ CV

`ExerciseItem.normaliseCvKey()` بيوحّد الأسماء زي `PUSHUP`, `SQUATS`, `PUSH_UPS` إلى المفاتيح الرسمية.  
لو مفيش مفتاح، `inferCvKey()` بيخمّن من اسم التمرين (إنجليزي أو عربي):

```text
squat / سكوات        → SQUAT
lunge / لنج          → LUNGE
shoulder / كتف       → SHOULDER_PRESS
dip / ديبس           → DIPS
plank / بلانك / بطن   → PLANK
superman / row / ظهر  → SUPERMAN
curl / كيرل           → BICEP_CURL
push / بريس / صدر     → PUSH_UP
```

---

## 6) SharedPreferences — الخريطة الكاملة

| Key | النوع | مين بيكتبه | مين بيقرأه |
|---|---|---|---|
| `api_base_url` | String | `setBaseUrl()` | `init()` / `baseUrl` |
| `auth_user_id` | String | `ensureGuestSession()` / `saveSession()` | `userId()` / onboarding |
| `auth_full_name` | String | `ensureGuestSession()` | الهوم / onboarding |
| `onboarding_complete` | bool | `ModelInputsPage` | `SplashPage` |
| `onboarding_profile` | String(JSON) | `UserInfoPage` + `ModelInputsPage` | UserInfo, ModelInputs, `ensurePlan()` |
| `recommendation_plan` | String(JSON) | `_runRecommendation()` / `savePlan()` | Dashboard, Nutrition, Workout |
| `last_cv_result` | String(JSON) | `LiveWorkoutPage` | `WorkoutPage` |
| `cv_camera_direction` | String (`front` / `back`) | `LiveWorkoutPage` | `LiveWorkoutPage` عند كل فتح |
| `auth_access_token` / `auth_refresh_token` | String | معطّل حاليًا | محفوظ للتوافق |

### شكل `onboarding_profile` بعد ما يتكتب كامل

```json
{
  "user_id": "00000000-0000-0000-0000-000000000001",
  "age": 26,
  "gender": "Male",
  "weight_kg": 75.0,
  "height_cm": 175.0,
  "goal": "Build Muscle",
  "activity_level": "active",
  "fitness_level": "beginner",
  "training_days": 3,
  "meals_per_day": 4,
  "minimum_budget": 0,
  "maximum_budget": 200,
  "currency": "EGP"
}
```

`UserInfoPage` بيستخدم spread (`...?previousProfile`) عشان **مايمسحش** المدخلات الإضافية لما المستخدم يرجع يعدّل بيانات جسمه.

---

## 7) رحلة المستخدم بالتفصيل

### 7.1 أول تشغيل (onboarding)

```text
main()
  ├─ detectBestBaseUrl()
  ├─ ensureGuestSession()
  └─ SplashPage
        └─ Get Started
              ├─ isOnboardingComplete() = false
              └─ UserInfoPage
                    ├─ Step 0: الطول / الوزن / العمر (sliders)
                    ├─ Step 1: النوع
                    ├─ Step 2: الهدف
                    └─ Continue
                          ├─ saveProfile({ جسم + user_id })   ← المدخلات الإضافية المحفوظة من قبل بتفضل موجودة
                          └─ ModelInputsPage
                                ├─ training_days  (2–5)
                                ├─ meals_per_day  (3–6)
                                ├─ fitness_level
                                ├─ minimum_budget / maximum_budget
                                ├─ currency
                                ├─ saveProfile(merge)
                                ├─ markOnboardingComplete()
                                ├─ generateRecommendation(كل القيم)
                                └─ DashboardPage
```

> الموديل بيُستدعى **مرة واحدة** بعد ما جزأين المدخلات خلصوا، مش في UserInfoPage.

### 7.2 تشغيل تاني

```text
SplashPage → Get Started
   ├─ onboarding_complete = true
   ├─ onboarding_profile  = موجود
   ├─ ensurePlan()        ← كاش أو regenerate
   └─ DashboardPage       ← ما بيسألش على البيانات تاني
```

### 7.3 تعديل البيانات من الهوم

الهوم فيه تلات أزرار في الهيدر:

| الزرار | الوظيفة |
|---|---|
| ✏️ | يفتح `UserInfoPage` بالقيم المحفوظة (بعد Continue يروح ModelInputsPage) |
| 🎚️ | يفتح `ModelInputsPage` مباشرة (أيام/وجبات/ميزانية) |
| 🔄 | `ensurePlan(force: true)` → استدعاء الموديل بالقوة |

### 7.4 installations قديمة

لو `onboarding_complete` موجود بس `onboarding_profile` غير موجود:

- Splash يروح الهوم.
- `ensurePlan()` يستخدم القيم التجريبية والافتراضية.
- زرار 🔄 يشتغل طبيعي ويطبّع `[MODEL RESPONSE]`.

---

## 8) الصفحة بصفحة — التربيط

### 8.1 `DashboardPage` — `lib/pages/dashboard_page.dart`

عند `initState`:

```dart
_api init → ensurePlan() → FitnessPlan.fromMap() → setState(_plan)
```

اللي بيظهر في الهوم:

- **السعرات**: `targetCalories` و`actualCalories` (إجمالي الخطة).
- **البروتين/الكربوهيدرات/الدهون**: `proteinG / carbsG / fatG` + سطر `actual_* g`.
- نسبة الشريط = `actual / target` (مع fallback لوActual = 0).
- **BMI / BMR / TDEE** من `assessment`.
- **الموديل**: `metadata.model_type`، `progression.action/confidence`، `warnings`.
- ملخص التمرين: `workoutTitle / splitType / trainingDays / exercises.length`.

الـ `_refreshPlan()`:

```dart
ensurePlan(force: true) → [_MODEL RESPONSE] في التيرمينال → SnackBar → setState
```

### 8.2 `NutritionPage` — `lib/pages/nutrition_page.dart`

- `initState()` → `ensurePlan()` → `FitnessPlan.fromMap()`.
- Daily target = `actualCalories / targetCalories` + نسبة مئوية.
- الماكرو = `actual_*` مقابل `target_*`.
- كرت بدل "الألياف" بيعرض **الميزانية**: `budgetFeasible` + `actualDailyCost`.
- الوجبات = `plan.nutritionMeals` (مش hard-coded).
- كل وجبة بتعرض اسمها (عربي/إنجليزي)، سعراتها، وأكلها عبر `NutritionFood.displayName()` + `servingLabel`.
- لو مفيش وجبات: رسالة "لا توجد وجبات في الخطة الحالية."

### 8.3 `WorkoutPage` — `lib/pages/workout_page.dart`

ترتيب مصادر التمارين:

```text
1) plan.workout.days[].exercises   (الموديل)
2) GET /api/v1/live/info           (كتالوج الباك إند)
3) FitnessPlan.defaultExercises    (fallback جوّه التطبيق)
```

بيعرض:

- "التمارين من: model plan / backend / built-in".
- مفتاح الـ CV لكل تمرين.
- آخر نتيجة CV من `last_cv_result`.

عند الضغط على Play:

```dart
normaliseCvKey(...) ?? inferCvKey(...) → LiveWorkoutPage(exerciseKey)
```

#### إصلاح الـ overflow

- البادجتان في `Row` مع `Flexible` و`maxLines: 1` + `ellipsis`.
- سطر المصدر/آخر نتيجة `maxLines: 2`.
- عنصر القائمة `BoxConstraints(minHeight: 72)` بدل `height` ثابت + `maxLines: 2`.
- كروت `Reps`/`Form Score` ارتفاعهم 86 مع `mainAxisSize.min`.
- اختبار على `360×640` باسم تمرين طويل بيفحص `tester.takeException() == null`.

### 8.4 `LiveWorkoutPage` — `lib/pages/live_workout_page.dart`

```dart
final url = ApiService.liveSocketUrlFor(widget.exerciseKey.toUpperCase());
// ws://<host>/api/v1/live/ws/track/<EXERCISE>
```

- يفتح الكاميرا ويرسل JPEG frames على الـ WebSocket.
- يستقبل JSON فيه `reps` و`form_score`.
- لو التكرارات اتغيرت → `ApiService.saveLastCvResult({exercise, reps, form_score, timestamp})`.
- `WorkoutPage` بيقرأها ويعرض "آخر نتيجة AI".

#### اختيار الكاميرا (أمامية / خلفية)

- في أعلى الشاشة فيه زرّين: `Back / خلفية` و`Front / أمامية`.
- عند الفتح بيقرأ `cv_camera_direction` من `SharedPreferences`؛ لو مفيش قيمة بيبدأ بالخلفية (السلوك القديم).
- تغيير الاختيار بيوقف image stream، ويتخلص من `CameraController` القديم، ويعمل initialize للعدسة الجديدة، ثم يكمل إرسال الفريمات على نفس الـ WebSocket.
- الاتصال بالـ socket ما بيقفلش عند تبديل الكاميرا؛ الفريمات بس بتبدأ من العدسة الجديدة.
- لو العدسة المطلوبة غير موجودة (جهاز فيه عدسة واحدة): بيتستخدم المتاح، وتظهر رسالة توضيح، والزرار بيتحدّثوا للعدسة الفعلية.
- التطبيق مقفول على `portraitUp` في `main.dart` عشان زاوية الكاميرا تكون ثابتة.
- قبل الإرسال، الفريم بيتدوّر بـ `sensorOrientation` بتاع العدسة (مثلاً 90 للخلفية و270 للأمامية) عشان الباك إند يشوف صورة واقفة مش مقلوبة.
- في الكاميرا الأمامية الفريم بيتعكس أفقيًا بعد التدوير، زي معاينة السيلفي بتاعة الـ plugin، فالـ skeleton بيرجع على نفس جهة الشخص المعروض.
- دالة `cvFrameTransform()` بتحسب التدوير والانعكاس، وفيه اختبار بيأكد القيم دي.
- رُفعت دقة الفريم من `low` إلى `medium` عشان الموديل يقدر يتبع الجسم أحسن، والـ JPEG بيتضغط بجودة 62.
- الاختيار محفوظ، فما بتتسألش عليه كل مرة تفتح فيها التتبّع.

### 8.5 `ModelInputsPage` — `lib/pages/model_inputs_page.dart`

شاشة جديدة مخصصة لباقي مدخلات الموديل:

- أشرطة: `training_days` (2–5)، `meals_per_day` (3–6).
-_dropdown_: `fitness_level`.
- حقول نصية: `minimum_budget`, `maximum_budget`, `currency`.
- تحقق: `maximumBudget > minimumBudget`، وإلا SnackBar أحمر.
- الحفظ = `saveProfile(merge)` + `markOnboardingComplete()` + `generateRecommendation()` + SnackBar أخضر + Dashboard.

### 8.6 `UserInfoPage` — `lib/pages/user_info.dart`

- 3 خطوات: جسم → نوع → هدف.
- `initState()` بيقرأ `onboarding_profile` ويعبّي sliders/الاختيارات.
- Continue بيحفظ بيانات الجسم بس ويروح `ModelInputsPage`.
- بيحوّل لـ `ModelInputsPage` باستخدام `pushReplacement` زي باقي التطبيق.

### 8.7 `SplashPage` — `lib/pages/splash_page.dart`

- زرار Get Started بيقرأ `onboarding_complete` + `onboarding_profile`.
- لو موجودين → `ensurePlan()` ثم `DashboardPage`.
- لو لا → `UserInfoPage` بالضيف.

### 8.8 `main.dart`

- `WidgetsFlutterBinding.ensureInitialized()`.
- `ApiService.init()` → `detectBestBaseUrl()` → `ensureGuestSession()`.
- `MaterialApp` مع `AppLocalizations` ودعم عربي/إنجليزي + RTL/LTR + Theme.

---

## 9) مخطط تدفّق البيانات (Data Flow)

```text
User inputs
  │
  ├─ UserInfoPage ──────────┐
  └─ ModelInputsPage ───────┤
                            ▼
                  SharedPreferences
                  onboarding_profile
                            │
                            ▼
              ApiService.ensurePlan()
                            │
                 (force ? استدعاء : كاش)
                            │
                            ▼
              POST /api/v1/rec/recommend
                            │
                 [MODEL RESPONSE] print
                            │
                            ▼
                 recommendation_plan (cache)
                            │
                            ▼
                 FitnessPlan.fromMap()
                            │
         ┌──────────────────┼───────────────────┐
         ▼                  ▼                   ▼
   DashboardPage      NutritionPage       WorkoutPage
 (ماكرو/سعرات)      (وجبات/ميزانية)     (تمارين + CV)
                                              │
                                              ▼
                                     LiveWorkoutPage
                                              │
                                    WS /track/{EXERCISE}
                                              │
                                              ▼
                                     last_cv_result
                                              │
                                              ▼
                                     WorkoutPage again
```

---

## 10) الاختبارات والتحقق

الأوامر:

```powershell
flutter analyze
flutter test
```

النتيجة الحالية:

```text
flutter analyze  → No issues found
flutter test     → 17/17 passed
```

الاختبارات الموجودة:

| الملف | بيختبر إيه |
|---|---|
| `test/model_and_cv_test.dart` | الـ payload المرسَل للموديل، المدخلات الإضافية، كتالوج `/live/info`، force refresh، `ensurePlan` بالقيم المحفوظة، رابط الـ WS، auto-detect، اختيار العدسة، حفظ اتجاه الكاميرا، وجود زرّي Front/Back، تدوير/عكس فريم الـ CV |
| `test/plan_display_test.dart` | تحليل الـ response الحقيقي، عرض الهوم، تعبئة UserInfoPage، تعبئة ModelInputsPage |
| `test/workout_overflow_test.dart` | مفيش overflow على 360×640 باسم تمرين طويل |
| `test/widget_test.dart` | اختبار التطبيق الأساسي |

---

## 11) خريطة الملفات

### Flutter

```text
lib/
├─ main.dart                         إقلاع + auto-detect + guest session + قفل portrait للـ CV
├─ app_translation.dart              عربي/إنجليزي
├─ services/
│  ├─ api_service.dart               كل الشبكة والتخزين
│  └─ fitness_plan.dart              JSON → UI models
└─ pages/
   ├─ splash_page.dart               البداية + تخطي onboarding
   ├─ user_info.dart                 الجسم/النوع/الهدف
   ├─ model_inputs_page.dart         الأيام/الوجبات/الميزانية  ★ جديد
   ├─ dashboard_page.dart            الهوم + أزرار التعديل والتحديث
   ├─ nutrition_page.dart            وجبات/ماكرو/ميزانية من الموديل
   ├─ workout_page.dart              تمارين الموديل + CV
   ├─ live_workout_page.dart         WebSocket + كاميرا (أمامية/خلفية + حفظ الاختيار)
   ├─ ai_coach_page.dart
   └─ store_page.dart
```

### Backend

```text
C:\Users\ASUS\Downloads\smart-fitness-backend\smart-fitness-backend\
├─ app/main.py                        FastAPI + router prefixes + /health + CORS
├─ app/routers/recommendation.py      POST /recommend
├─ app/routers/live_cv.py             /info + /ws/track/{exercise}
└─ app/recommendation/schemas.py      RecommendationRequest + Response
```

---

## 12) استكشاف الأخطاء

| المشكلة | السبب المحتمل | الحل |
|---|---|---|
| `[MODEL RESPONSE]` مش بيظهر | السيرفر مش شغال أو الـ URL غلط | شغّل uvicorn على `0.0.0.0` وافتح `/health` |
| الموبايل ما بيوصلش | المستخدم `10.0.2.2` على جهاز حقيقي | استخدم `http://192.168.1.3:8000` أو غيّره من Splash |
| الهوم بيعرض أرقام قديمة | الكاش لسه محفوظ | اضغط 🔄 (force refresh) |
| الموديل بيرجع 422 | قيم خارج نطاق الباك إند | تأكد `training_days 2–5`, `meals 3–6` |
| مفيش تمارين في Workout | الموديل رجّع بدون `workout.days` | بيتحوّل تلقائي لـ `/live/info` ثم fallback |
| الـ CV مش متصل | مفتاح التمرين مش مدعوم | استخدم واحد من الـ 8 مفاتيح الرسمية |
| الكاميرا الأمامية مش موجودة | الجهاز فيه عدسة واحدة | التطبيق يستخدم المتاح ويعرض رسالة، والزرار بيتحدّث |
| الـ skeleton مش على الشخص | فريم مقلوب أو معكوس | Hot Restart؛ التطبيق دلوقتي بيدوّر الفريم ويعكس فريم الأمامية قبل الإرسال |
| البيانات بتتسأل تاني | `onboarding_profile` مش محفوظ | خلّي الـ onboarding يتكمل لآخر شاشة |
| عايز أبدأ من جديد | مسح الجلسة | `ApiService.clearSession()` (بيحتفظ بالـ profile) |
| overflow في التمارين | اشتغلت على نسخة قديمة | Hot Restart بعد التغييرات |

> بعد أي تعديل في Dart: اعمل **Hot Restart** مش Hot Reload فقط.

---

## 13) القرارات والتقييدات المهمة

1. **Auth مقفول**: مفيش login/register شغال؛ المستخدم ضيف بـ UUID ثابت.
2. **مصدر الحقيقة**: الباك إند، مش قيم وهمية في الـ UI.
3. **الـ fallback leaked**: القيم التجريبية بتستخدم فقط لما مفيش بيانات محفوظة، عشان زرار التحديث يفضل يشتغل.
4. **مفيش Git repo** في `D:\Mobile-App-main`، فكل التغييرات local.
5. **الـ budgets** بالـ `EGP` افتراضيًا، وقابلة للتعديل من الشاشة الجديدة.
6. **الـ CV** بيستخدم أسماء uppercase في الرابط، و`Uri.encodeComponent` عشان الأمان.
7. **الطباعة** بالـ `print` مقصودة عشان تظهر في stdout.

---

## 14) سجل التغيير من البداية للنهاية

1. إصلاح الباك إند وربط الـ router prefixes وتأكيد `/health`.
2. تأكيد `POST /api/v1/rec/recommend` و`GET /api/v1/live/info`.
3. إضافة `[MODEL RESPONSE]` printing في `ApiService`.
4. توسيع `fitness_plan.dart` ليقرأ كل أقسام الـ response.
5. ربط الهوم بالقيم الحقيقية (سعرات/ماكرو/BMI/BMR/TDEE/موديل).
6. إضافة زرار ✏️ و🔄 في الهوم.
7. تحويل النيوترشن من ثابت إلى model-driven (وجبات وأكل وميزانية).
8. تحويل Workout إلى model-first + كتالوج CV + last result.
9. تثبيت رابط WebSocket على `/ws/track/{exercise}`.
10. SharedPreferences للـ Splash وUserInfo مع prefill.
11. إضافة `ModelInputsPage` لباقي مدخلات الموديل + حفظها + إرسالها.
12. إضافة زرار 🎚️ في الهوم للوصول المباشر للشاشة الجديدة.
13. إصلاح كل الـ overflow في شاشة التمارين + اختبار على شاشة صغيرة.
14. `flutter analyze` نظيف و`flutter test` 13/13 (وقبل زرار الكاميرا).
15. إضافة اختيار الكاميرا الأمامية/الخلفية في شاشة الـ live CV مع حفظ الاختيار.
16. إصلاح التراكينج: قفل الوضع الرأسي، تدوير الفريم بـ `sensorOrientation`، وعكس فريم الأمامية قبل الإرسال، ورفع الدقة لـ `medium`.
17. تحديث الاختبارات: `flutter test` 17/17.

---

**الخلاصة:** التطبيق دلوقتي بياخد بياناته كلها من نموذج الباك إند، بيحفظها، بيسمح بتعديلها، بيطبع الاستجابة في التيرمينال، وبيربط التمارين بالـ computer vision بدون overflow.
