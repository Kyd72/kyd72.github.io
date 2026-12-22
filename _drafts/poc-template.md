---
lang: en
layout: page
title: "CVE-XXXX-XXXXX"
description: "<One sentence: the product and the class of vulnerability.>"
permalink: /tools/cve-xxxx-xxxxx/
---

<!--
Template for a CVE proof-of-concept page. Copy this file to
pages/tools/cve-xxxx-xxxxx.md, fill it in, then add it to _data/tools.yml
(type: poc) so its card appears on the Tools & PoC tab.

For the French version, copy this file to pages/tools/cve-xxxx-xxxxx-fr.md,
set `lang: fr`, keep the same `permalink`, and translate the body.

Rules (see CLAUDE.md): only a CVE that is already public and fixed (or
coordinated with the vendor); always name the affected versions and the fix;
the PoC is for testing exposure on systems you are allowed to test, never
aimed at a specific third party.
-->

[<i class="fas fa-arrow-left fa-xs"></i> All tools](/tools/){: .hub-back }

[<i class="fab fa-github"></i> View on GitHub](https://github.com/Kyd72/<repo>){: .hub-back target="_blank" rel="noopener" }

| CVE | Product | Affected versions | Fixed in |
| :-- | :------ | :---------------- | :------- |
| CVE-XXXX-XXXXX | <product> | <range> | <version> |

## Summary

<What the vulnerability is, in a few sentences, and what the PoC demonstrates.>

## Test your exposure

```bash
# how to check a system you are allowed to test
```

## Mitigation

<The fix: upgrade to the patched version, or the vendor's workaround.>

## References

- Vendor advisory: <link>
- CVE record: https://www.cve.org/CVERecord?id=CVE-XXXX-XXXXX

> For authorized security testing and education only. Run it only against
> systems you own or have explicit permission to test.
{: .prompt-warning }
