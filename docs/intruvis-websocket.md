# DigitalOcean setup for Intruvis Remote build 74

Keep the existing native listeners, server keys, relay advertisement and QB2 endpoint. The Windows customer client tries native registration first. After four unanswered registration attempts or a transport error, it uses RustDesk WebSockets. A failed WebSocket registration returns to native on the next retry. A native relay socket failure can also use WSS while UDP registration stays online.

## Server checks

1. Confirm that remote.intruvis.com resolves to the intended proxy, including any AAAA record. Allow inbound TCP 443 through the DigitalOcean and host firewalls. Install a trusted certificate with its chain for that name.
2. Verify the running hbbs and hbbr WebSocket listeners. The example assumes their default ports on the proxy host. For containers use the private service addresses. Keep both upstream ports private.
3. Merge these locations into the existing HTTPS virtual host. Preserve other routes. Validate the configuration before reloading.

```nginx
location = /ws/id {
    proxy_pass http://127.0.0.1:21118;
    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header Upgrade $http_upgrade;
    proxy_set_header Connection "upgrade";
    proxy_read_timeout 120s;
    proxy_send_timeout 120s;
}

location = /ws/relay {
    proxy_pass http://127.0.0.1:21119;
    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header Upgrade $http_upgrade;
    proxy_set_header Connection "upgrade";
    proxy_read_timeout 120s;
    proxy_send_timeout 120s;
}
```

## Acceptance before promotion

Use an authorized test workstation and a coordinated technician. Launching the executable can notify QB2. Do not record IDs or passwords.

- Confirm native registration and a direct session on an unrestricted connection.
- On a test network permitting WSS but blocking native traffic, confirm HTTP 101 on both paths, approve a session, transfer screen updates for over two minutes and disconnect. Verify denial prevents control and elevation still requires consent.
- Repeat with UDP registration available and native relay TCP unavailable. Confirm the relay upgrade. A slow native timeout may require a new technician attempt.
- In staging, verify a certificate mismatch fails closed. Interrupt the network and restore it. Confirm no duplicate notification.
- Verify a matching QB2 acknowledgement, a mismatched acknowledgement and a ten-second timeout. Only the matching acknowledgement should show success. Check manual credentials and retry after failure.

To roll back the proxy change, remove only the added locations, validate and reload. Retain native service throughout.
