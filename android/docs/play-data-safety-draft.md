# Android release privacy review, not submitted

Scope: reviewed Android implementation, com.savemoneykid. This is an internal review draft, not approved store copy or a substitute for the published privacy policy.

| Implemented path | Leaves the phone | Draft Play classification / item to verify |
| --- | --- | --- |
| Guest ledger, receipts, barcode, preferences, cart, reminders, QR/photo processing and recap creation | No automatic transfer by those features. The user can choose a destination when sharing supported items. | Not collected through these flows. Explain that a selected share destination receives what the user shares. Review any user-initiated sharing exception against the final payload and destination. |
| Google sign-in / reauthentication | Google ID token, challenge identifier, native app authentication session. Token can contain identifying claims such as subject, email and name. | Optional Personal info: User IDs, email address and name as applicable. Account management. Verify exact claims used and retained on the backend, and review Google Play services Credential Manager SDK telemetry before answering all collection/sharing questions. No access to contacts, mail or Drive requested. |
| Explicit save of optional profile fields | Gender, date-only date of birth, occupation, revision / request context. | Optional Personal info: Other personal info; Account management or App functionality as applicable. Sync only those deliberately saved fields with same-account member service. Confirm processing, retention and deletion coverage. |
| User-confirmed issue report and reply lookup | The content entered, category, App version/platform/client time; idempotency key and report credentials for request/reply handling. No automatic identity, attachments, ledger or barcode details. | Optional Other user-generated content, App functionality or Developer communications as applicable. Layered transport protection does not mean end-to-end encryption to support staff. Verify feedback retention, who can access it and whether/how an anonymous report can be deleted. Do not promise that deleting a member account deletes an unlinked anonymous report. |
| Public catalog and events, product image retrieval | Public HTTP requests go to publisher or image hosts; ordinary connection metadata can be visible to the service. | Confirm actual service/IP logging and retention plus data practices of each direct catalog image host before declaring diagnostics, identifiers, sharing or ephemeral processing. App HTTP payload transmits no member or ledger identifier for these requests in the reviewed client. |
| External shopping links | Opens another app or browser using a user-selected product link that can include affiliate attribution. | Disclose referral links in terms/privacy; confirm the final external-link handling against Play's user-initiated disclosure guidance. Do not claim no data is shared on the basis of client source alone. |
| Account deletion | Same-account reauthentication and a deletion/cancel command. | Mobile self-service is implemented with mocks; verify authenticated device flow, expiry and associated-data treatment with authorized account testing. Keep a web request path users can find without installing the app, and verify it signed out and signed in. |

Local data and account deletion are different actions. Android disables ordinary app backup and device transfer for private app data in the manifest and data extraction rules. Android deletes App-private data on app data clear or uninstall, not files the user already exported or shared. Account deletion should remove member data according to the operated service policy, not local ledger data. Arrival at a sign-in wall is not proof that a visible web deletion flow works after sign-in.

Before Play entry or publication: confirm deployed service/SDK behavior, retention and backup windows, user-facing contact, web deletion path and final policy URL, and obtain approval of the exact listing and disclosures. The existing public website policy needs an Android-specific revision or companion policy; do not replace it or enter this draft in the Console without approval. An explicit app privacy policy and a self-service deletion resource both need to be verified in the actual final release configuration.

Sources:
- https://support.google.com/googleplay/android-developer/answer/10787469?hl=en
- https://support.google.com/googleplay/android-developer/answer/13327111?hl=en
- https://developer.android.com/identity/sign-in/credential-manager-siwg
- https://savemoneykid.yayalin.com/privacy
- https://savemoneykid.yayalin.com/account
