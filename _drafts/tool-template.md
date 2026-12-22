---
lang: en
layout: page
title: "<tool-name>"
description: "<One sentence: what the tool does.>"
permalink: /tools/custom-tools/<slug>/
---

<!--
Copy this file to pages/tools/custom-tools/<slug>.md and fill it in, then add the item
to `items` in _data/tools.yml (section: custom-tools) so that its card appears.
The back link and the GitHub link come from there.

French version: copy it to pages/tools/custom-tools/<slug>-fr.md, set `lang: fr`,
keep the same permalink and translate the title, the description and the body.

Rules: see CLAUDE.md.
-->

{% include tool-header.html section="custom-tools" slug="<slug>" %}

**<tool-name>** <one or two sentences: what it does and the problem it solves.>

## Install

```bash
# one command, copy-paste
```

## Usage

```bash
# the common case
```

## OPSEC

<Why it blends in: which living-off-the-land binaries (LOLBAS) it uses, what it
avoids writing to disk, what it leaves in logs.>

## Detection and mitigation

<How a defender spots it and shuts it down. Required: no evasion without its
countermeasure.>

## Authorized use

This tool is for security testing you are authorized to perform, and for
education. Do not run it against systems you do not own or have explicit
permission to test.
