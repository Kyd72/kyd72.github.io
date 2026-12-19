---
lang: en
title: "tmd5-0: the model never sees your data"
date: 2026-12-19 09:00:00 +0100
categories: [tmd5-0, Design]
tags: [ai, pentest, mcp, privacy, llm-security]
description: Why I built a pentest orchestrator where the AI model drives the tools but only ever sees tokens, never real IP addresses, hostnames or credentials.
pin: true
---

AI models are getting good at driving pentest tools. Give one a shell and a target, and it will run `nmap`, read the output and pick the next step. The problem is everything that sentence takes for granted.

When a model runs your tools directly, three things happen:

1. **Your client's data leaves the engagement.** Every IP address, hostname and password hash in a tool's output goes into the model's context, which means it goes to a provider and stays in a conversation history.
2. **The model becomes a security boundary.** If it decides what is in scope, a hallucination or a wrong guess can send traffic to a system you were never authorized to test.
3. **The target can talk to your agent.** A banner, a web page or a file name returned by a scan can carry instructions. That is prompt injection, and the model has no reliable way to tell data from orders.

I did not want to solve these with a longer system prompt. A rule that holds only when the model behaves is not a control. So I built **tmd5-0** around one decision: the model proposes, and deterministic code verifies and executes.

## Tokens instead of values

The engagement file holds the sensitive data: scope, domains, credentials. The model never receives any of it. It gets tokens:

| What the model sees | What it stands for |
| --- | --- |
| `IP_0001` | a real IP address in scope |
| `HOST_0007` | a real hostname |
| `CRED_0001` | a username and its secret |

When the model asks to scan `HOST_0007`, the orchestrator resolves the token, checks the real target against the scope and builds the real command. When the tool answers, the orchestrator turns every real value back into a token before anything returns to the model.

The model can still reason. It knows that `HOST_0007` exposes SMB and that `CRED_0001` works on it. It just cannot leak what it never had.

## Three layers on the way back

Replacing values in text is fragile, so tmd5-0 does not rely on it alone.

- **Allowlisted views.** Each tool declares which fields of its output may go back to the model. The question is "what do we send", not "what do we remove". If a parser fails, the model gets an empty view, never raw error output.
- **Tokenization.** The fields that are allowed through have their real values replaced by tokens.
- **Egress check.** As a last net, the response is compared with every real value the orchestrator knows. One match blocks the entire response.

## Two boundaries made of code

The orchestrator builds the command from the canonical form of the target. `10.10.10.5`, its octal form, its hexadecimal form and its IPv6-mapped form all name the same machine, so they are reduced to one form (or refused) before the scope check. Otherwise an allowlist could be bypassed by changing the notation.

The attack machine then runs a minimal runner that exposes no shell. It receives a ready-made argument list, checks it again against its own allowlist of binaries and options, and executes it as is. A `; rm -rf /` placed in an argument is just a harmless string handed to the tool.

## The human sees what the model cannot

Real commands and real values still have to be visible to someone. That someone is the operator. A console bound to `127.0.0.1` shows the actual command for every sensitive action (remote code execution, credential dumping, Active Directory writes) and waits for an approval. That channel is separate from the model's channel, and nothing from it is ever relayed to the model.

## What this does not solve

I would rather state the limits than let you find them.

- The egress check filters what returns to the model. It does not control what the attack machine sends to the network. A firewall does that.
- IP pinning against DNS rebinding covers some tools today, not all of them.
- The full chain still needs more validation on a real lab before I call it production ready.

## What comes next

The repository is private while I finish that validation, and a public release is in preparation. In the next posts I will go through the guardrails in detail, and explain why I keep the engine separate from the playbooks that tell it how to test.

If you work on AI agents for security and want to compare notes, find me on [GitHub](https://github.com/Kyd72).
