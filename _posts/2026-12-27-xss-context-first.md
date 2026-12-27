---
lang: en
title: "XSS: look at the context first"
date: 2026-12-27 13:00:00 +0100
categories: [OSCP Notes, Web]
tags: [oscp, web, xss, javascript]
description: "Where your text lands in the page decides everything. Reflected, stored or DOM, and what an alert box really proves."
---

## When to use this

When text you send is displayed again: search, profile, comment, error message, ticket, file name. XSS does not attack the server, it attacks **the person who reads the page**, which becomes interesting when this person is an administrator.

## Quick commands

Send a unique word followed by special characters, and see which come back unchanged:

```bash
curl -s 'http://10.10.10.10/search?q=zq7%22%27%3C%3E' | grep -n -o '.\{40\}zq7.\{20\}'
```

Then choose the test that suits the place:

```text
<script>alert(document.domain)</script>
<img src=x onerror=alert(document.domain)>
" autofocus onfocus=alert(document.domain) x="
';alert(document.domain);//
javascript:alert(document.domain)
```

## How it works

The browser cannot tell the site's code from your text once both are in the same page. So look at the source code around your word before trying anything.

| Your text lands | What you need | Test |
|---|---|---|
| between two tags | `<` and `>` | 1 or 2 |
| in an attribute | the attribute's quote | 3 |
| in a JavaScript string | the string's quote | 4 |
| in a link (`href`) | nothing special | 5 |

If the necessary character comes back as `&lt;` or `&quot;`, this context is protected. Look for another place where the same value is displayed.

### Three kinds

| Kind | Where the text is | Who is affected |
|---|---|---|
| Reflected | in the request | whoever follows your link |
| Stored | in the database | everyone who opens the page |
| DOM | in the browser's JavaScript | whoever follows your link |

For DOM XSS, the server's response may be harmless. Look in the scripts for what is read from the address (`location.hash`, `location.search`) and written to the page (`innerHTML`, `document.write`).

### When you do not see the result

A support ticket is read by someone else, elsewhere. Place an image pointing to your machine, and wait for the visit:

```bash
python3 -m http.server 8000
```

```html
<img src="http://10.10.14.5:8000/seen-by-admin">
```

A request with a browser's user agent means that the page was opened with your HTML active.

### What it is worth

A cookie marked `HttpOnly` cannot be read by JavaScript. But the script acts **from within the victim's session**: it can read pages and send forms in their name. In a report, show this effect, such as a changed setting on a test account, rather than an alert box.

## Common mistakes

- **Trying lists of payloads without reading the source.** The context gives the answer in one minute.
- **Testing `<script>` with `innerHTML`.** The browser does not run it. The image does.
- **Forgetting the browser.** `curl` shows the source, not the execution. Confirm in a real browser.
- **Leaving a stored payload in place.** Real users will run it. Note where you put it, and remove it.

## Detection and mitigation

- Encode at output, according to the context. Modern frameworks do it by default: look for places where it is bypassed (`innerHTML`, `dangerouslySetInnerHTML`, `|safe`).
- To accept rich text, use a maintained library such as DOMPurify.
- Add a content security policy without `unsafe-inline`, as a second barrier.
- Mark session cookies `HttpOnly`, `Secure` and `SameSite`.
- Collect the policy's violation reports: they show attempts.

## References

- [OWASP: Cross Site Scripting Prevention](https://cheatsheetseries.owasp.org/cheatsheets/Cross_Site_Scripting_Prevention_Cheat_Sheet.html)
- [PortSwigger: XSS contexts](https://portswigger.net/web-security/cross-site-scripting/contexts)
- [CWE-79](https://cwe.mitre.org/data/definitions/79.html)
