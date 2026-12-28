---
lang: en
title: "The API behind a mobile app"
date: 2026-12-28 10:10:00 +0100
categories: [Mobile Security, Mobile Testing]
tags: [mobile, api, web, access-control]
description: "The app is the door, the data is behind it. List the routes, then ask the same question for each one: who checks that this is mine?"
---

## When to use this

As soon as you can see the application's requests. If this is not yet the case, start with [traffic and pinning](/posts/android-traffic-and-certificate-pinning/).

## Quick commands

The code reveals routes that the screens never show. The last line targets Retrofit, a very common library on Android:

```bash
jadx -d src app.apk
grep -rhoE 'https?://[A-Za-z0-9./_-]+' src | sort -u | grep -vE 'android\.com|w3\.org|google\.com/'
grep -rhoE '@(GET|POST|PUT|PATCH|DELETE)\("[^"]*"\)' src/sources | sort -u
```

Then the most profitable test, with two accounts, A owning order 1001:

```bash
curl -s -H "Authorization: Bearer $TOKEN_A" https://api.corp.local/v1/orders/1001
curl -s -H "Authorization: Bearer $TOKEN_B" https://api.corp.local/v1/orders/1001
curl -s https://api.corp.local/v1/orders/1001
```

The first response must succeed. The other two must fail.

## How it works

The developer controls the application's screens, and tends to think that nobody will send anything else. An unavailable button is not a refusal: only the server's response counts.

| Test | Question | Usual name |
|---|---|---|
| change the identifier | can I read what belongs to someone else? | BOLA, IDOR |
| call an administration route | does the server check my role? | BFLA |
| add fields | does it accept what the screen does not offer? | mass assignment |
| replay after logout | is the session really closed? | session management |
| repeat 100 times | is there a limit? | rate limiting |

### Adding fields

Read an object, note the fields it returns, then send them back in a modification:

```json
{ "name": "Test", "role": "admin", "isPremium": true }
```

Read the object again afterwards. A `200` response does not mean that the field was taken into account.

### Old versions

A mobile application is not updated by everyone on the same day. The API therefore keeps old versions, sometimes with fewer checks. Compare `/v1/` and `/v2/` for the same action, and keep an old APK if the client provides one.

### The keys found in the code

| Key | To check |
|---|---|
| Google Maps | restricted to the application's name and signature? |
| Firebase | do the database rules require an authenticated user? |
| private service (payment, SMS, cloud) | it should never be there: report it immediately |

A Firebase key in an application is normal: it identifies the project. It is the access rules that protect the data.

For tokens, see [JWT](/posts/jwt-what-the-signature-protects/).

## Common mistakes

- **Stopping once the pinning is bypassed.** This is the beginning of the test.
- **Trying random identifiers in production.** Use two accounts that you own.
- **Trying a found key on a third-party service.** It may be out of scope. Ask first.
- **Forgetting random identifiers.** A UUID is hard to guess, but it does not replace a check: it often appears in another response.

## Detection and mitigation

- Check on the server, for each object, that it belongs to the caller. A test for each route, with two accounts, prevents it from coming back.
- List the accepted fields explicitly, and refuse the others.
- Set an end date for old versions, and require a minimum version of the application.
- Limit requests by account, not just by address.
- Alert when an account reads many consecutive identifiers or receives a series of `403`.

## References

- [OWASP API Security Top 10](https://api-security.owasp.org/editions/2023/en/0x11-t10/)
- [Firebase: API keys](https://firebase.google.com/docs/projects/api-keys)
- [CWE-639: Authorization Bypass Through User-Controlled Key](https://cwe.mitre.org/data/definitions/639.html)
