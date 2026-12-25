# Intruvis Remote V1 support request API

This is a proposed contract for a separate backend. This repository contains
the Windows client only. Registration and remote assistance do not depend on
the API, Resend or QB2.

## Request

POST `https://intruvis.com/api/v1/remote-support/request` with
`Content-Type: application/json`. To target a test deployment, set the build
environment variable `INTRUVIS_SUPPORT_URL` to its full HTTPS URL before running
`scripts/build-intruvis-windows.ps1`. Remove the variable for production. Use a
trusted hostname and a plain path without query parameters, fragments or
credentials. The URL is public in the binary. TLS uses normal certificate
validation and redirects are disabled.

```json
{
  "request_id": "487472aa-e609-48f6-b1a2-5c06848f4d53",
  "device_id": "123456789",
  "hostname": "SUPPORT-PC",
  "client_version": "1.5.5"
}
```

All four fields are required strings. The main customer window automatically
submits once the configured server reports online, the registration key is
confirmed and the ID is available. The ID has no display spaces. The hostname
is the OS computer name. The version is the running application version.
No password, username, fingerprint, hardware ID, files, email addresses,
tokens or session content belong in this message.

## Acknowledgment and retry

Accept a new request with HTTP 202 only after durable enqueue. Return 200 for
a replay that has already been accepted. Both responses must contain a JSON
object no larger than 4096 bytes with the matching request ID and boolean
acceptance flag.

```json
{"accepted":true,"request_id":"487472aa-e609-48f6-b1a2-5c06848f4d53"}
```

“Support request sent” means accepted by the backend. It does not confirm
email delivery or that a technician has seen the message. An HTML page,
a redirect, a mismatched ID, an empty response or any other HTTP status is a
failure. Suggested errors use a small JSON object such as
`{"accepted":false,"error":"rate_limited"}`. Use 400 for malformed input,
409 for conflicting reuse of an ID, 413 for oversized requests, 415 for
unsupported content types, 429 for throttling and 503 for temporary failure.
Do not echo customer data or provider errors.

The client creates a random UUIDv4 per main application launch and keeps it
in memory. There is one automatic attempt. Version lookup and the HTTP request
including response body each have a 10-second limit. Failure opens the manual
credentials panel and offers a user-triggered retry when ready. A retry uses
the same UUID and serialized body, even if the earlier response was lost.
Reconnection and widget rebuilds do not start additional attempts. After
success no further submissions occur until relaunch. The client does not
queue work on disk. Closing it cannot retract an already accepted request.

## Backend requirements

- Treat this as a public, unauthenticated endpoint. A UUID is an idempotency
  key, not proof of identity. Limit requests by trusted source IP, device ID
  and overall delivery volume. Apply bounded queues, monitoring and abuse
  controls before enabling production mail.
- Limit the body to 4 KiB and validate strict UTF-8 JSON, field types and
  allowed keys. Require a UUIDv4, a numeric ID string (retain leading zeros)
  or supported custom ID (ASCII letter followed by 5–15 letters, digits,
  underscores or hyphens). Bound numeric IDs to 32 digits, hostnames to 255
  characters and versions to 64. Reject control characters, embedded URI
  options and invalid syntax. Escape every displayed value. Never accept mail
  headers, recipients, target URLs or commands from the client.
- Enforce uniqueness atomically on request_id. Store a payload digest and
  enqueue one outbox entry in the same transaction. Return the existing
  acknowledgment for an identical accepted replay, including concurrent
  submissions. Reject conflicting payloads. Back the mail worker with durable
  deduplication and pass the UUID as the provider idempotency key. Keep records
  through the supported retry period and document expiry. A lost response
  after expiry can otherwise cause duplicate delivery.
- Hostnames may contain personal information. Disclose this automatic transfer
  before distribution. Minimize logs, redact bodies and link parameters,
  restrict access, encrypt stored data and define short retention periods for
  requests, mail, deduplication records and backups.

## Technician workflow

A backend worker sends one Resend notification with server-managed sender,
recipient and credentials. Include the support ID, useful request context
and an ordinary HTTPS link on an approved Intruvis domain. Prefer an opaque,
short-lived link token resolving to the validated ID. No technician sign-in is
required in V1. The page offers to open the locally registered RustDesk client
with `rustdesk://<ID>` and a manual ID fallback. Avoid exposing identifiers to
analytics, referrers or unrelated redirects. Neither the page nor the email
contains a temporary password. The link starts a request only. The customer
must still approve it locally. Monitor delivery failures separately.

## Verification

Run `flutter test --no-pub test/support_request_test.dart` from flutter.
For live validation, build against staging and check one enqueue per launch,
an acknowledgment lost after enqueue, and an unreachable endpoint. In each
case use a stock technician client, test rejection and approval with and
without a supplied password, verify the active state, then end assistance.
Confirm both processes close and the next launch has a fresh UUID.
