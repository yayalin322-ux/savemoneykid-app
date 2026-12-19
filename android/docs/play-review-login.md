# Android 0.4.5 Play review login

Google sign-in remains the default member sign-in. Google Play reviewers can select 「審查用登入」 at initial sign-in or Settings → 帳號. Provide the dedicated credentials privately through Play Console App Access. Never place a credential in a source file, build setting, APK/AAB, support message or screenshot.

The Android client sends review credentials over the same exact HTTPS origin to the `/api/account/review` API only. Review credentials have no other use. A login creates a new isolated subject. The review profile and account-deletion screens use a bearer scoped to review routes. Reauthentication uses the same review credentials plus the current review bearer; the server must rotate that bearer while preserving the subject. Normal Google membership endpoints, credentials and cookies do not participate. The isolated review backend must be configured and validated before submission.
