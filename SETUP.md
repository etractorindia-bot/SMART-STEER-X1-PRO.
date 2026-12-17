# X1 PRO Cloud — one-time setup (about 15 minutes)

Everything runs on Firebase's **free Spark plan**. No server to maintain, no
Cloud Functions, no credit card.

Until you finish this, the website still builds and the Android app still works
fully offline. The dashboard and cloud sync switch on once the secrets exist.

The backend is Firebase Authentication and Cloud Firestore; app clients access
Firestore directly, with `firestore.rules` enforcing roles, record ownership,
licence activation and enquiry validation. There is no trusted service-account
credential in either client. The service-account key below is used only by the
GitHub deploy workflow and must never be added to the app or website.

## 1. Create the Firebase project
1. Go to <https://console.firebase.google.com> → **Create a project**
   (e.g. `robotrac-x1pro`). Google Analytics is not needed.
2. **Build → Authentication → Get started → Email/Password → Enable → Save.**
3. **Build → Firestore Database → Create database** → location
   **asia-south1 (Mumbai)** → *Start in production mode*.
4. **Build → Hosting → Get started** → just click through (the deploy is done
   by GitHub).
5. **Project settings (⚙) → General → Your apps → Web (`</>`)** → name it
   `x1pro-web` → Register. Copy `apiKey`, `projectId`, `appId` from the code
   shown.

## 2. Create a deploy key
1. **Project settings → Service accounts → Generate new private key** → a
   `.json` file downloads.
2. Open <https://console.cloud.google.com/iam-admin/iam> (same project), find
   `firebase-adminsdk-…@….iam.gserviceaccount.com` → ✏ **Edit** → **Add
   role**: `Firebase Admin` and `Service Usage Consumer` → Save.

## 3. Add GitHub secrets
Repository → **Settings → Secrets and variables → Actions → New repository
secret**:

| Name | Value |
|---|---|
| `FIREBASE_API_KEY` | `apiKey` from step 1.5 |
| `FIREBASE_PROJECT_ID` | `projectId` |
| `FIREBASE_APP_ID` | `appId` |
| `FIREBASE_SERVICE_ACCOUNT` | the whole content of the `.json` file |

Optional, under the **Variables** tab: `CONTACT_PHONE`, `CONTACT_EMAIL`
(shown on the website).

## 4. Deploy
**Actions → Web & Firebase → Run workflow**, then **Actions → Android APK →
Run workflow**.

* Website + dashboard: `https://<projectId>.web.app`
* Login: `https://<projectId>.web.app/login`
* New APK (with cloud sync): artifact of the Android run.

## 5. Make yourself admin
1. On the website, **Login → Create account** with your email.
2. Firebase console → **Firestore → users →** your document → change `role`
   from `operator` to `admin`.
3. Reload the dashboard — Licences, Users and Enquiries appear.

## Backend data and access

* `users/{uid}` stores the account profile and `admin`, `dealer` or `operator`
  role. Public registration always creates an unassigned operator; promote the
  first administrator manually as above.
* `licences/{key}` stores generated keys and their activation state. A key can
  be activated only once at a time; an operator can activate an unassigned key
  or one assigned to their dealer.
* `devices`, `fields` and `jobs` carry `ownerUid` and `dealerUid`. Operators see
  their own records, dealers see records assigned to them, and admins see all.
* `enquiries` accepts validated public contact-form submissions; only admins
  can read them or change their status.

The **Web & Firebase** workflow deploys hosting, Firestore rules and indexes
after the Firebase secrets are configured. Do not grant the service account
broader permissions than required for those deployments.

## Daily use
* **Dealers**: they create an account; you set their role to `dealer` in
  *Users*. Assign operators and licences to them.
* **Licences**: *Licences → Generate keys*. Give one key with each kit.
* **Tractor**: in the app tap the **SIGN IN** chip → sign in → enter the
  licence key and tractor name → *Activate*. It then appears in *Live fleet*,
  and every run is saved under *Jobs & reports*.
* **Tablet replaced?** *Licences → Reset* lets the key be activated again.

## Free-tier limits
Spark gives 50,000 reads and 20,000 writes per day. A running tractor writes
about 1,500 times per working hour (telemetry every 5 s + job updates), so
roughly **10 tractor-hours a day** stay free. For more, switch the project to
the pay-as-you-go Blaze plan (cost is very low) or raise
`CloudSync.liveInterval` in `lib/src/cloud/cloud_sync.dart`.
