# Member API contract, offline preparation

Run `bash ios/tests/member-api/run.sh` using Swift 5.9+ for the mock-transport tests. These tests never touch a website, session store, Google account, or ledger. The native App still opens the device-only profile draft and disabled deletion preview. No production transport is included.

## Before activation

- Compare responses to the deployed native contract: route, app client verification and token audience, native session exchange and expiry, auth challenge for recent sign-in, CSRF/origin policy where relevant, and account-deleted versus expired-session outcomes. The web browser cookie and the feedback session are not native member credentials.
- Bind every request to the verified session and Google subject used when the screen opened. Treat sign-out, account changes (including a return to the same account), and session invalidation as replacement generations. No automatic replay of POST, DELETE or stale PUT after auth/errors. After an unconfirmed mutation, refresh first and let the person decide what to do next.
- DELETE sends the current snapshot’s requestId. App deadline controls UX only; the server atomically checks session, request ID and deadline. On 409 deletion_request_changed, show the new snapshot and never retry automatically with a replacement ID. An unspecified 409 is not interpreted as cancellation success.
- `status:none` only says there is no pending request. Do not show completed, auto-create a new membership or restore data based on it. Confirm same-device reauthentication, handling of the separate device-only profile draft after account deletion, and the expected re-registration UX. Do not change the local ledger or Google account.
- When adding the connected profile form, keep the local draft separate; review before copying an old draft to the server. On revision conflict show both values and require a deliberate retry. Only gender, date-only birthDate, and occupation belong in this contract. No preference, behavior, receipt, ledger or cart data.
- Run Xcode build, real-device sign-in/reauth and cancellation, and isolated staging checks with a disposable account. Test one Google subject across App and site plus a second unrelated subject. Release remains off until verification and approval.
