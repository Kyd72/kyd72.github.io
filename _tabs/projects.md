---
lang: en
icon: fas fa-terminal
order: 1
---

## tmd5-0: a pentest orchestrator where the model never sees your data

**tmd5-0** lets an AI model (Claude Desktop, an API, or a local LLM) drive real pentest tools, without ever trusting it with anything sensitive.

Most AI pentest agents send target IP addresses, hostnames and credentials straight into the model's context. That means client data leaves the engagement and lands in a provider's logs and in the conversation history. tmd5-0 is built on the opposite rule:

> **The model never sees a raw value.** It works only with tokens such as `IP_0001`, `HOST_0007` or `CRED_0001`. Real values exist only on the orchestrator, in an encrypted vault.
{: .prompt-tip }

### How it works

```text
   OPERATOR                   ORCHESTRATOR                    ATTACKER
   (the model + you)          (holds the secrets)             (Kali tools, no shell)
  +----------------+        +-----------------------+       +---------------------+
  | model sees     |  MCP   | detokenize            |  SSH  | runner re-checks    |
  | TOKENS only    | -----> | check scope           | ----> | the command against |
  | e.g. HOST_0001 |        | build the REAL command|       | its own allowlist,  | --> target
  |                | <----- | retokenize the output | <---- | then runs it        |
  +----------------+        +-----------------------+       +---------------------+
    UNTRUSTED ZONE            BOUNDARY 1 (code)               BOUNDARY 2 (code)

  Separate channel, for the human only: an operator console on 127.0.0.1
  shows the real command and real values, so you can approve or refuse.
```

1. **The model proposes.** It calls a typed tool through MCP, using tokens.
2. **Code decides.** The orchestrator resolves the token to the real target, puts it in canonical form, checks it against the engagement scope, and builds the actual command.
3. **A second boundary re-checks.** The runner on the attack machine validates the command against its own independent allowlist and executes it without a shell.
4. **Output is filtered before it returns.** Each tool declares which fields may go back to the model, values are tokenized again, and a final egress check blocks the whole response if a single real value is found in it.
5. **You stay in control.** Sensitive actions wait for your approval in the operator console, where you see the real command.

### Design rules

- **Security is deterministic code, not a prompt.** A protection that only holds because the model behaves well is not a protection. Every control can be tested without an LLM.
- **Fail closed.** On any doubt (an exception, a missing config, an unexpected case), the answer is no.
- **No shell on the attack machine.** Commands are passed as argument lists, never as strings a shell would interpret.
- **The most exposed machine knows the least.** The attack machine only holds a hash of the engagement, not the scope or the secrets.

### Current state

- 80 tools exposed to the model through MCP, all tokenized: recon, web, DNS, TLS, JWT, Active Directory, OSINT and supervised exploitation.
- An operator console with an approval screen, an emergency stop and an attack graph.
- About 2,000 automated tests, with 100% branch coverage required on the security modules.
- Written in Python, under the Apache 2.0 license.

### Honest limits

- The egress check protects what flows back to the model. It is not a filter on the attack machine's outgoing traffic; that job belongs to a firewall.
- IP pinning against DNS rebinding is done for some tools and still has to be extended to the others.
- Command and control implants, persistence, mass exfiltration and EDR evasion are out of scope by design.

### Status

The repository is private while I finish validating it on a real lab. A public release is in preparation. Read the design write-up: [The model never sees your data](/posts/tmd5-0-the-model-never-sees-your-data/).
