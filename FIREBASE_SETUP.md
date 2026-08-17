# Firebase setup for ScholarSetu

The app already contains the Firebase code. Complete these one-time steps using
the Firebase account that will own the SIH project.

1. Create a Firebase project at `console.firebase.google.com`.
2. Add an Android app with package name `com.example.scholar_setu` and add a
   Web app.
   For Android, add your debug/release SHA-1 and SHA-256 fingerprints in
   Firebase Project Settings; Google Sign-In and phone authentication require
   them.
3. In **Authentication > Sign-in method**, enable Email/Password, Google and
   Phone. Add your web domain to **Authorized domains**.
4. Create a Firestore database in Production mode.
5. Install the FlutterFire CLI, sign in, then run from this project directory:

```powershell
dart pub global activate flutterfire_cli
flutterfire configure
```

Select the Android and Web apps. The command replaces the placeholder
`lib/firebase_options.dart` and generates platform configuration files.

6. Deploy the security rules in `firestore.rules`. In Firebase Console open
  **Firestore Database → Rules**, replace the editor contents with this
  project's `firestore.rules` file, then click **Publish**. Alternatively, if
  Firebase CLI is logged in, run:

   ```powershell
   firebase.cmd deploy --only firestore:rules --project missed-scholarship-sih
   ```

   This step is required before a signed-in user can create
   `students/{uid}` with their profile fields.

7. Enable Firebase Storage and deploy `storage.rules`. Student document uploads
   are limited to PDF/JPG/PNG files below 10 MB.

## Firestore data shape

`students/{uid}` stores the student profile: `name`, `email`, `phoneNumber`,
`course`, `year`, `state`, `category`, `gender`, `marks`, `annualIncome`, and
`role`.

`scholarships/{id}` is managed by an admin and should contain `title`,
`provider`, `amount`, `deadline`, `tags`, `isActive`, plus eligibility fields
such as `eligibleStates`, `maxAnnualIncome`, `categories`, and `courses`.

`applications/{id}` stores `studentId`, `scholarshipId`, `status`,
`createdAt`, and `updatedAt`.

Create the first admin by changing that verified user's `role` to `admin` in
the Firebase Console. Do not expose an in-app "make admin" action.

Never put a Firebase service-account key inside the Flutter app.
