---
lang: en
layout: page
title: "CVE-XXXX-XXXXX"
description: "<One sentence: the product and the class of vulnerability.>"
permalink: /tools/poc/<slug>/
---

<!--
Copy this file to pages/tools/poc/<slug>.md and fill it in, then add the item
to `items` in _data/tools.yml (section: poc) so that its card appears.
The back link and the GitHub link come from there.

French version: copy it to pages/tools/poc/<slug>-fr.md, set `lang: fr`,
keep the same permalink and translate the title, the description and the body.

Rules: see CLAUDE.md.
-->

{% include tool-header.html section="poc" slug="<slug>" %}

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
