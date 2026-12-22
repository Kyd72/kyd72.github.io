---
lang: en
title: Tools & PoC
icon: fas fa-screwdriver-wrench
order: 3
---

Custom tooling and proof-of-concept exploits I build for authorized engagements, each with its own page here and its code [on GitHub](https://github.com/Kyd72).

> This section is being prepared. Nothing is released yet: the tools and PoCs below will appear as I publish them.
{: .prompt-info }

## Tools

Small, focused utilities, made to be installed in one command and to leave as little trace as possible: they lean on living-off-the-land binaries (LOLBAS) and avoid dropping artifacts, because OPSEC matters on a real engagement. Each page explains what the tool does, how to install it, how to use it, and how a defender can detect and stop it.

{% include tools-list.html type="tool" %}

## PoC

Proof-of-concept exploits for published CVEs, to understand a vulnerability and to test whether a system is exposed. Each page names the affected product and versions, links to the vendor advisory, and gives the fix or mitigation.

{% include tools-list.html type="poc" %}

## Rules

- **Authorized use only.** Everything here is for security testing you are allowed to run and for education. No tool or PoC is aimed at a specific third party.
- **Published vulnerabilities only.** A PoC is written only for a CVE that is already public and fixed (or coordinated with the vendor), never for an undisclosed flaw.
- **Detection comes with evasion.** Every OPSEC technique is explained with how to detect and mitigate it, so the page is useful to defenders too.
- **The blog presents, GitHub hosts.** The code lives in its repository; the page here explains the design, the install and the usage.
