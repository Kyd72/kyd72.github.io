---
lang: en
title: "Web enumeration: what to look at before attacking"
date: 2026-12-27 09:00:00 +0100
categories: [OSCP Notes, Web]
tags: [oscp, web, enumeration, ffuf]
description: "Virtual hosts, content discovery, technology and source review, in an order that avoids missing the real application."
---

## When to use this

On every HTTP or HTTPS port, not only 80 and 443. The aim is to know what the application is, what it runs on and what it accepts as input, before sending the first payload.

## Quick commands

First contact: headers, technologies, and the names in the certificate:

```bash
export IP=10.10.10.10
curl -skI http://$IP/
whatweb -a 3 http://$IP/
openssl s_client -connect $IP:443 </dev/null 2>/dev/null | openssl x509 -noout -subject -ext subjectAltName
```

Virtual hosts. Add every name you find to `/etc/hosts`, then look for others:

```bash
echo "10.10.10.10 corp.local" | sudo tee -a /etc/hosts
ffuf -w /usr/share/seclists/Discovery/DNS/subdomains-top1million-20000.txt \
  -u http://corp.local/ -H "Host: FUZZ.corp.local" -ac
```

Content, with extensions that match the technology:

```bash
ffuf -w /usr/share/seclists/Discovery/Web-Content/raft-medium-directories.txt -u http://corp.local/FUZZ -ac
ffuf -w /usr/share/seclists/Discovery/Web-Content/raft-medium-words.txt -u http://corp.local/FUZZ -e .php,.txt,.bak,.zip -ac
curl -s http://corp.local/robots.txt
curl -s http://corp.local/.git/HEAD
```

Parameters of a page that seems to do nothing:

```bash
ffuf -w /usr/share/seclists/Discovery/Web-Content/burp-parameter-names.txt -u "http://corp.local/page.php?FUZZ=test" -ac
```

## How it works

One address can serve several sites, and the server chooses with the `Host` header. Browsing by IP often shows a default page while the real application answers only to its name. That is why names come before directories: content discovery on the wrong host finds nothing.

`-ac` lets ffuf learn what a "not found" answer looks like and hide it. Without it, a site that returns 200 for everything fills the screen.

What to note for each application:

| Element | Where to look | What it is for |
|---|---|---|
| Product and version | footer, `readme`, `changelog`, page source | known vulnerabilities |
| Language | extensions, cookies (`PHPSESSID`, `JSESSIONID`), headers | which attacks make sense |
| Inputs | forms, parameters, cookies, headers, JSON | what to test |
| Hidden routes | JavaScript files, `robots.txt`, sitemap | pages with no link to them |
| Names | author pages, comments, e-mail addresses | a user list |

### An exposed .git folder

If `/.git/HEAD` answers with `ref: refs/heads/...`, the source code can usually be rebuilt, history included. A password removed in the latest version is still in an older one:

```bash
git-dumper http://corp.local/.git/ ./site
git -C site log --oneline
git -C site log -p | grep -iE "passw|secret|token"
```

## Common mistakes

- **Testing by IP only.** Check redirects and certificates for names first.
- **One wordlist, one level.** Run discovery again inside each folder found, and once more with a session after login.
- **Ignoring 401 and 403.** They prove that something exists there.
- **Skipping the page source.** Comments and JavaScript often give the version or an API route in seconds.
- **Default credentials forgotten.** On a known product, try the documented ones once before anything complex.

## Detection and mitigation

- Remove `.git`, backups and archives from the web root, and deny access to dotfiles in the server configuration.
- Do not rely on an unlisted name or path to protect an administration page: restrict it by network and authentication.
- Hide version banners. It does not fix anything, but it slows down automated sorting.
- Alert on a high rate of 404 from one source, and on many different `Host` values.

## References

- [ffuf](https://github.com/ffuf/ffuf)
- [OWASP Web Security Testing Guide](https://owasp.org/www-project-web-security-testing-guide/)
- [MITRE ATT&CK T1595: Active Scanning](https://attack.mitre.org/techniques/T1595/)
