# Google Play submission guide

Do [SETUP.md](SETUP.md) first, including *Release build*. Replace `<projectId>`
with your Firebase project ID.

## Before you upload
1. GitHub → **Settings → Secrets and variables → Actions → Variables** → add
   `CONTACT_EMAIL`. It is shown in the public privacy policy, so use a business
   address. The release build stops without it.
2. **Actions → Web & Firebase → Run workflow** on the release branch. This
   publishes the website and the database rules that allow account deletion.
3. Open `https://<projectId>.web.app/privacy` and `/delete-account` in a private
   window. Read the policy carefully. It is a draft: have your lawyer check it
   and add your registered company name and address.
4. **Actions → Android APK** with **Customer release** ticked. Upload the `.aab`.

## Developer account
* A personal account created after 13 November 2023 must first run a closed test
  with at least 12 testers for 14 days in a row.
* Keep **Play App Signing** on. Google then holds the app key, and a lost upload
  key can be reset.
* The app ID `in.robotrac.steer` can never change after the first upload.

## Store listing
* **App name:** RT Smart Steer X1 PRO
* **Short description:** Plan field passes and headland turns, and simulate tractor coverage.
* **Full description:**

> RT Smart Steer X1 PRO helps you plan field work before you start the tractor.
>
> • Enter field size, implement width, headland and overlap
> • See straight AB passes and headland turns drawn to scale
> • Simulate the job to check time, distance and worked area
> • View phone GPS, and read a GNSS receiver over Bluetooth or USB
> • Works offline, in English, Hindi and Marathi
> • Optional account to save fields and job reports to the cloud
>
> This app is a planning simulator. It does not steer, control or send commands
> to any vehicle.

Do not say "auto steer" or "automatic guidance" in the listing or pictures. The
app does not do that, and Google rejects misleading claims.

You also need a 512 × 512 icon, a 1024 × 500 feature graphic, and phone and
tablet screenshots.

## App content answers
| Question | Answer |
|---|---|
| Privacy policy | `https://<projectId>.web.app/privacy` |
| Ads | No |
| App access | Some parts need a login. Give a test email, password and an unused licence key |
| Target age | 18 and over |
| Government, financial, health, news | No |
| Account creation | Yes, email and password |
| Account deletion URL | `https://<projectId>.web.app/delete-account` |

## Data safety answers
Encrypted in transit: **Yes**. Users can request deletion: **Yes**.

| Data type | Collected | Required? | Purpose |
|---|---|---|---|
| Name, email address | Yes | Required for an account | Account management |
| Phone number | Yes | Optional | Account management |
| User IDs | Yes | Required for an account | Account management, app functionality |
| Device or other IDs | Yes | Required for a licence | App functionality, fraud prevention |
| Precise location | Yes | Optional | App functionality. Only receiver readings the user queues and syncs |
| Other user-generated content (fields, jobs) | Yes | Optional | App functionality |

**Shared:** a dealer linked to an account can see its details, tractors, fields
and jobs. If your dealers are separate businesses, mark those types as shared.
Precise location is not visible to dealers. Google Firebase is a service
provider, which does not count as sharing.
