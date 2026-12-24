# X1 PRO Cloud — one-time setup (about 15 minutes)

Everything runs on Firebase's **free Spark plan**. No server to maintain, no
Cloud Functions, no credit card.

Until you finish this, the website still builds and the Android app still works
fully offline. The dashboard and cloud sync switch on once the secrets exist.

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

Under the **Variables** tab: `CONTACT_EMAIL` (needed for a release; shown in the
privacy policy and on the website) and, if you like, `CONTACT_PHONE`.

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

## Release build
Do steps 1 to 5 above first. A release build stops with a list of what is
missing if any secret is not set.

### 1. Create your private signing key (once)
On your own computer, with Java installed:

```bash
keytool -genkeypair -v -keystore robotrac-upload.jks -alias upload \
  -keyalg RSA -keysize 4096 -validity 10000
```

Choose a strong password. **Back up the file and the password in two safe
places.** If you lose them, customers who installed the APK directly can never
update without uninstalling. Never commit the file or send it in a chat: this
repository is public.

### 2. Add the key to GitHub
Turn the file into text:

* Windows PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("robotrac-upload.jks")) | Set-Clipboard`
* Mac: `base64 -i robotrac-upload.jks | pbcopy`
* Linux: `base64 -w0 robotrac-upload.jks`

Then add these repository secrets:

| Name | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | the text from the command above |
| `ANDROID_KEYSTORE_PASSWORD` | the keystore password |
| `ANDROID_KEY_ALIAS` | `upload` |
| `ANDROID_KEY_PASSWORD` | the same password, unless you set another one |

### 3. Build
**Actions → Android APK → Run workflow** → choose the release branch → tick
**Customer release** → **Run**. Download the artifact named `…-RELEASE-…`:
the `.aab` is for Google Play, the `.apk` is for direct installation.

For each later release, raise `version` in `pubspec.yaml` (both the version and
the number after `+`) and set the same version in `lib/src/app_info.dart`.

For Google Play, continue with [PLAY_STORE.md](PLAY_STORE.md).

### 4. Tablets that already have a test build
Android refuses to install the release over a build signed with the development
key. Uninstall the old app first. **This deletes fields and logs saved only on
that tablet.**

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

## V10.2 configuration checklist
Use the existing Firebase project and client configuration secrets above. Never commit service account keys or paste them into chat. Verify Authentication and Firestore rules in a staging project before production deployment. Run the Android workflow on develop/v10.0 only. Cloud sync remains disabled until valid configuration is supplied. Phone GPS and external NMEA parsing are read-only; physical steering remains disabled.
