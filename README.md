# Owli

A mobile study companion built with Flutter/Dart and Firebase, aligned with **UN SDG 4 (Quality Education)**. Owli helps students organize subject-based study notes and practice active recall with manual flashcard decks.

## MVP Scope

- **Authentication & Isolation:** Email/password sign-up and sign-in via Firebase Auth with per-user data isolation (`users/{uid}/...`).
- **Subjects & Notes:** Subject folders and plain-text note CRUD.
- **Flashcards & Study Mode:** Manual flashcard decks, Q/A card editor, flip-card study sessions (`Got It` / `Still Learning`), and basic progress tracking.

## Project Structure

```text
lib/
├── core/
│   ├── navigation/
│   │   ├── app_routes.dart
│   │   └── app_shell.dart
│   └── theme/
│       ├── app_colors.dart
│       ├── app_spacing.dart
│       └── app_theme.dart
├── features/
│   ├── account/
│   │   └── presentation/screens/account_screen.dart
│   ├── auth/
│   │   ├── data/auth_repository.dart
│   │   └── presentation/sign_in_screen.dart
│   ├── decks/
│   │   └── data/
│   │       ├── deck_providers.dart
│   │       └── deck_repository.dart
│   ├── flashcards/
│   │   ├── data/
│   │   │   ├── mock/
│   │   │   │   ├── mock_decks.dart
│   │   │   │   └── mock_study_store.dart
│   │   │   └── repositories/mock_study_repository.dart
│   │   ├── domain/
│   │   │   ├── models/
│   │   │   │   ├── deck.dart
│   │   │   │   ├── flashcard.dart
│   │   │   │   └── study_progress.dart
│   │   │   ├── repositories/study_repository.dart
│   │   │   └── services/study_session_controller.dart
│   │   └── presentation/
│   │       ├── create_deck_screen.dart
│   │       └── screens/
│   │           ├── create_deck_screen.dart
│   │           ├── create_flashcard_screen.dart
│   │           ├── deck_details_screen.dart
│   │           ├── deck_library_screen.dart
│   │           └── study_session_screen.dart
│   ├── home/
│   │   └── presentation/screens/home_screen.dart
│   └── notes/
│       └── presentation/screens/notes_screen.dart
├── widgets/
│   ├── empty_state.dart
│   ├── error_state.dart
│   ├── loading_state.dart
│   ├── section_header.dart
│   └── stat_tile.dart
├── main.dart
└── study_preview.dart
```

## Getting Started (Local Setup)

### Prerequisites

- **Flutter SDK** (`stable` channel, Dart `^3.14.0`)
- **Android Studio** or **VS Code** (with Flutter & Dart extensions)
- **Android device or emulator** (API 24+)

### Setup & Run

```bash
# 1. Clone the repository
git clone https://github.com/DreiLunar/Owli.git
cd Owli

# 2. Switch to the active integration branch
git checkout dev

# 3. Install dependencies
flutter pub get

# 4. Run on a connected Android device or emulator
flutter run

# 5. Run the test suite
flutter test
```

> **Note:** Local Firebase configuration files (`lib/firebase_options.dart` and `android/app/google-services.json`) are gitignored and must be generated or added locally before running the full Firebase-backed app.

## Branch Workflow

- `main`: Stable release builds and verified APK milestones
- `dev`: Active integration branch
- `feature/*` & `docs/*`: Working branches merged into `dev` via Pull Requests

## Team & Roles

| Role | Member | Responsibilities |
| :--- | :--- | :--- |
| `3Y-1 Lead / Integration` | Von | Coordination, integration, release APK, submission |
| `3Y-2 Flutter / UI` | Tine | Navigation, UI screens, subject & note CRUD, video editing |
| `3Y-3 Firebase / Data` | Nath | Authentication, Firestore schema, security rules, setup docs |
| `3Y-4 Study / QA` | Ed | Flashcard decks, study mode, automated & physical device QA |

## Architecture & Database Notes

### Firebase setup

1. Install and authenticate the Firebase CLI, then enable **Email/Password** under Firebase Authentication. New accounts receive a Firebase verification link; unverified users are held on the verification screen and cannot access Firestore data. They can resend the email, open the link in Gmail, and return to the app to refresh verification. The email address is verified through Firebase Auth; the app does not restrict sign-up to `gmail.com` addresses.
2. Create the Firestore database in `asia-southeast1` if it does not exist.
3. Generate the local FlutterFire configuration for the existing Firebase project:

```bash
dart pub global activate flutterfire_cli
flutterfire configure --project=owli-e6f45 --platforms=android
```

This generates the gitignored `lib/firebase_options.dart` and `android/app/google-services.json` files. Then deploy the repository's Firestore rules and indexes:

```bash
firebase deploy --only firestore:rules,firestore:indexes
```

### Firestore collections

| Path | Purpose | Ownership |
| :--- | :--- | :--- |
| `users/{uid}` | Profile name, email, creation/update timestamps | The matching authenticated UID |
| `users/{uid}/studyDays/{yyyyMMdd}` | Daily reviewed-card totals, completed Pomodoro focus minutes, and update time | The matching verified authenticated UID |
| `users/{uid}/studySettings/weeklyGoal` | Weekly card and focus-minute targets | The matching verified authenticated UID |
| `subjects/{subjectId}` | Subject title, color, owner ID | The matching authenticated UID |
| `notes/{noteId}` | Note title/content, subject ID, tags, owner ID, timestamps, archive flag, and trash expiry | The matching authenticated UID; note subject must belong to the same user |
| `decks/{deckId}` | Deck title, description, subject ID, owner ID, timestamps, archive flag, and trash expiry | The matching authenticated UID |
| `decks/{deckId}/cards/{cardId}` | Question, answer, source note ID, timestamps | Owner of the parent deck |
| `sharedDecks/{code}` and `/cards/{cardId}` | Read-only deck snapshot for invite-code cloning | Any verified user can read; only its owner can create or remove it |
| `studyGroups/{code}` | Group name, owner UID, member UID list, timestamps; the 8-character document ID is the invite code | Verified members can list; verified users with a code can read and join |
| `studyGroups/{code}/members/{uid}` | Member UID, role (`owner`, `editor`, `viewer`), join timestamp | Group members can read; owners manage roles; users can remove their own membership |
| `studyGroups/{code}/tasks/{taskId}` | Task title/details, status, creator, assignee, timestamps | Members can read; Owners and Editors can create, update, or delete |
| `progress/{uid~deckId~cardId}` | Recall result, last review, due timestamp, repetition count, ease factor, and interval days | The matching user and owned deck/card |

Sign-up sends a Firebase Auth email verification link. The app holds unverified accounts on the verification screen; after Firebase confirms the address, the app refreshes the ID token and creates `users/{uid}` with the username and email. Profile edits update Firebase Auth and the profile document. Firestore rules require the ID token's `email_verified` claim for cloud data. The AI generator checks the signed-in user's verified state in the app before sending note text to Firebase AI Logic. Notes and subjects use snapshot listeners in the Notes screen; sign-out cancels those listeners before Firebase Auth signs out.

Subject deletion is blocked while notes still reference the subject. Move or delete those notes first. Firestore rules enforce verified account access, ownership for reads and writes, and ensure a note can only reference one of its owner's subjects.

The Account screen can export a full archive as JSON or CSV through the native save dialog. The archive includes profile, subjects, notes, decks (with cards), study groups (with members and tasks), progress, study-day activity, and study settings. CSV uses `collection,id,data_json` columns, with each document represented as JSON in the final column. Exports are loaded from Firestore server data and saved locally through the system file picker.

The Account screen offers permanent account deletion for email/password and linked OAuth providers. Users reauthenticate with the selected provider, then the app deletes owned notes, study progress, deck cards, decks, shared deck snapshots, owned study groups and their tasks/members, removes the user from groups owned by classmates, subjects, study-day/settings documents, and the profile before deleting the Firebase Auth user. Bulk Firestore deletion uses batches of up to 400 documents and can be retried if the process stops partway through. Phone, anonymous, and Firebase-only provider reauthentication are not supported in-app yet; Firebase Storage attachments are also not part of cleanup.

Notes and decks now have Active, Archive, and Trash views. Items moved to Trash can be restored for 30 days, then are permanently removed the next time that user's Notes or Decks library syncs. The purge walks deck cards before deleting a deck, so subcollection data is cleaned up too. This is app-triggered cleanup rather than an automatic server TTL policy: Firestore TTL deletes require billing and do not cascade into subcollections. The updated deck rules must be deployed before cloud archive/trash actions work:

```bash
firebase deploy --only firestore:rules
```

Accessibility settings are available from the Account tab. Text size is adjusted alongside the system text scale, high-contrast mode sets Flutter's accessibility media flag, and reduced motion disables animations for widgets that respond to Flutter's `disableAnimations` signal. The app caps content width at 1,200 logical pixels; Notes and Decks adapt from one column on phones to two columns on tablets and three columns on wide desktop windows. Full tablet master-detail layouts and a complete high-contrast redesign of the custom color palette remain pending.

### OW-040: hosted AI flashcard generation

The Quick Actions flashcard generator calls Firebase AI Logic with the Gemini Developer API and automatically falls back to the existing local text extractor when the hosted service, network, quota, or response parsing fails. It sends the selected note's title and body, limits input to 20,000 characters and output to 12 cards, and returns editable drafts. Generated cards are saved only after the user reviews and saves them.

The app uses the stable Gemini 3.8 Flash model with a JSON response schema. Firebase manages provider authorization, so no Gemini API key is stored in the app or Secret Manager. App Check is initialized with its debug provider in debug builds and Play Integrity in release builds. Since this direct client integration has no server-side per-user rate limiter, usage is bounded by Firebase AI Logic and Gemini Developer API quotas. The app checks email verification before sending a request, but this check is client-side; Firestore data remains protected by its verified-email security rules. The earlier Blaze-based `functions/` source remains in the workspace but is no longer referenced by `firebase.json` or used by the app.

#### Enable Firebase AI Logic on Spark

1. In the Firebase console for `owli-e6f45`, open **AI Services → AI Logic → Get started** and select **Gemini Developer API**. Choose its free tier and keep the project on Spark; no Gemini API key or Cloud Functions deployment is needed. The free tier has limited model access and request quotas.
2. In **Security → App Check → Apps**, register the Android app with Play Integrity for release builds.
3. Run a debug build. App Check's debug provider prints a debug token in Logcat. In the Firebase console, open that Android app's **Manage debug tokens** page and allowlist the token. Keep debug tokens private and out of source control.
4. Install the Flutter packages and run the app:

```bash
flutter pub get
flutter run
```

Firebase AI Logic requires valid App Check attestation; requests without it are rejected. Review **Security → App Check → APIs** to confirm enforcement and request status. The Firebase AI Logic free tier is available on Spark; paid models/features or usage beyond free quotas may require billing.

### OW-041: AI reviewer, quizzes, and summaries

The Quick Actions sheet can open AI study tools for a saved note. Summary creates concise review notes, Quiz builds multiple-choice questions with explanations, and Reviewer asks a question, accepts a free-response answer, and evaluates understanding with topics to revisit. Firebase AI Logic uses the same configured Gemini model and App Check setup as OW-040. Note text and reviewer answers are sent to Firebase AI Logic while online.

If the hosted request fails, the app uses a local text-based fallback. Its summaries take the first few complete sentences, quiz questions are assembled from note sentences, and reviewer feedback uses simple keyword overlap. The UI labels fallback output so learners can distinguish it from model-generated results. The reviewer’s weak-topic list is kept only for the current screen session; persistent study history is deferred to progress insights.

The AI study tool is available from **Quick Actions → select a saved note → Summary, Quiz & Reviewer**. Keep App Check debug tokens private. Review generated summaries and feedback before relying on them.

### Spaced repetition

Study ratings feed an SM-2-style schedule per card. “Got It” maps to recall quality 4 and “Still Learning” to quality 2. The scheduler updates repetition count, ease factor (minimum 1.3), interval days, and the next due timestamp. New cards are due immediately; the first successful review is scheduled for one day, the second for six days, and later successful intervals use the ease factor. A missed card returns to a one-day interval.

The Study Deck queue orders overdue and new cards before future reviews. Deck details show each card’s due state and provide a **Review Due Now** action. Existing progress records without scheduling fields remain readable and receive a schedule the next time that card is reviewed. Firestore progress records now include `repetitionCount`, `easeFactor`, `intervalDays`, and a timestamp-valued `nextReviewAt`; Firestore rules validate those fields on scheduled updates. The rules also allow a signed-in user to read a missing progress document only when its deterministic ID is prefixed with that user's UID. This is needed for the transaction that reads a new card's progress before creating its first record. No new composite index is needed because due cards are ordered locally after the existing per-user/deck progress query.

### OW-044: Pomodoro, reminders, and streaks

Deck details now opens **Pomodoro, reminders & streaks**. The timer offers 25/50-minute focus blocks and 5/10-minute breaks; completing a focus block adds its minutes to the signed-in user's study activity. Completed flashcard sessions record reviewed-card totals. Current and longest streaks are calculated from active local calendar days, with activity saved in `users/{uid}/studyDays/{yyyyMMdd}`. The daily reminder is opt-in, asks for OS notification permission, and stores its time on the device. Android schedules it inexactly to avoid requesting exact-alarm access; the operating system or device battery policy may delay delivery.

Deploy the updated rules before using cloud streak tracking:

```bash
firebase deploy --only firestore:rules
```

Streak freeze/recovery and push notifications are not included in this milestone.

### Progress insights

The Study tools screen now links to a progress dashboard. It shows daily reviewed-card and focus-minute totals from the last 14 days, plus reviewed and mastered card counts by subject. Mastery uses each card's latest saved result; it is not historical answer accuracy because the current progress schema stores only the latest result per card. Older study days appear only if activity was recorded in Firestore.

### Calendar view

Study tools now includes a month calendar with due review counts, recent recorded activity, scheduled study sessions, and the opt-in daily reminder. Users can add and remove future study sessions. Those session appointments are saved locally on the device and do not trigger a separate notification. Activity visible in the calendar uses the last 14 days currently returned by the insights repository; review due dates come from each card's saved SRS schedule.

### OW-043: Text and PDF note import

The Notes screen has an import menu beside **+ New Note**. It accepts a UTF-8 `.txt` file up to 2 MB or a `.docx` file up to 5 MB, extracts text, uses the filename as the suggested title, and opens the normal note editor so the user can choose a subject and edit before saving. DOCX import extracts paragraph text only; it does not preserve formatting or embedded images. It can also send a PDF up to 12 MB to Firebase AI Logic and generate an editable note draft. The user confirms before the PDF is sent, and can review or change the generated title and text before saving. The original PDF is not stored by this import flow. The note editor now provides Markdown-backed formatting for bold, italic, highlight, inline code, headings, and numbered/bulleted lists; the markup stays in the note body so existing Firestore note storage and search keep working. Notes can also be labeled with up to 10 tags, which are searchable and included in exports. Note cards strip these markers in their short previews. On-device OCR is available from the Notes import menu for JPG, JPEG, PNG, WebP, and BMP images up to 12 MB, and scanned PDFs up to 12 MB and 30 pages. Android renders PDF pages locally and ML Kit extracts Latin-script text on-device; users review and edit the result before saving. Temporary page images are removed after OCR, and source files are not uploaded or attached. Cloud PDF attachments remain pending because Firebase Storage requires the Blaze plan.

The Decks library also supports CSV flashcard import. Choose a delimiter, select the question and answer columns, mark whether the first row is a header, and preview the cards before creating a deck in the current subject. Quoted CSV cells are supported, and imports are limited to 450 cards per deck. TXT note import and CSV deck import use the native file picker.

Search and filters cover note titles, bodies (including OCR text), tags, and subject names; deck titles and descriptions; and card fronts and backs. The Home screen search button opens a unified search across the signed-in user's notes, decks, and cards. Results load from Firestore when search opens and selecting a result takes the user to Notes or Study. Notes accept up to 10 comma-separated tags (30 characters each), which are saved with the note and included in account exports. Card lists can also be filtered by New, Learning, Due, or Mastered status. Deck libraries are scoped to the selected subject.

Deck sharing creates an 8-character code for a read-only snapshot. The deck owner can copy the code from the deck actions menu; a classmate enters it from the Decks import menu, and the app clones the shared cards into the currently selected subject. Shared snapshots are stored in `sharedDecks/{code}` with card subdocuments. They remain available until the owner's account is deleted; live sync and per-code revocation are not implemented.

### OW-042: Study groups and task board

From **Study tools → Study groups**, verified users can create a group and share its 8-character invite code, or join a group with a code. Group boards show To Do, In Progress, and Done task columns. Owners and Editors can create tasks, assign them to group members, and move task status; Viewers can read the board. Owners can change a member between Editor and Viewer. Task changes arrive through a Firestore snapshot listener. This milestone does not yet share decks live within a group, and groups are limited to 100 members.

Group records use `studyGroups/{code}` with `members/{uid}` and `tasks/{taskId}` subcollections. The Firestore rules enforce membership, role permissions, valid field sets, and invite-only reads by document ID. Before using groups in Firebase, deploy the current rules:

```bash
firebase deploy --only firestore:rules
```

### Study goals and achievements

The Study tools screen lets users set weekly card and focus-minute goals; setting either target to zero disables that metric. Daily totals are compared against the goals, and badges unlock for milestones including a first study day, 100 reviewed cards, five hours of focus, and seven- or thirty-day study streaks. Goals are stored at `users/{uid}/studySettings/weeklyGoal`; activity totals remain in each user's `studyDays` records. Firestore rules limit goal values to 5,000 cards and 3,000 focus minutes per week.

Deploy the rules before saving cloud goals:

```bash
firebase deploy --only firestore:rules
```

Firestore indexes are configured in `firestore.indexes.json`. Add any composite index requested by Firestore when a new query requires one.

