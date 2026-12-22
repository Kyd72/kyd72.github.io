---
lang: en
layout: page
title: "<tool-name>"
description: "<One sentence: what the tool does.>"
permalink: /tools/<slug>/
---

<!--
Template for a tool page. Copy this file to pages/tools/<slug>.md, fill it in,
then add the tool to _data/tools.yml (type: tool) so its card appears on the
Tools & PoC tab.

For the French version, copy this file to pages/tools/<slug>-fr.md, set
`lang: fr`, keep the same `permalink: /tools/<slug>/`, and translate the body.

Rules (see CLAUDE.md): authorized use only; the code lives on GitHub and the
page presents it; every OPSEC technique is paired with how to detect and
mitigate it.
-->

[<i class="fas fa-arrow-left fa-xs"></i> All tools](/tools/){: .hub-back }

[<i class="fab fa-github"></i> View on GitHub](https://github.com/Kyd72/<repo>){: .hub-back target="_blank" rel="noopener" }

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
