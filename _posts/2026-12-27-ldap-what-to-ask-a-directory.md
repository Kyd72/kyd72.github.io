---
lang: en
title: "LDAP: what to ask a directory"
date: 2026-12-27 11:50:00 +0100
categories: [OSCP Notes, Services]
tags: [oscp, ldap, active-directory, enumeration]
description: "Tell Active Directory from OpenLDAP, build the right login name, and read the attributes that lead somewhere."
---

## When to use this

When port 389, 636, 3268 or 3269 is open. LDAP does not give a shell: it tells you who exists, who can do what, and sometimes a password that someone wrote in a description field.

## Quick commands

Without an account, ask for the root of the directory, then try to read it:

```bash
ldapsearch -x -H ldap://10.10.10.10 -s base namingContexts vendorName dnsHostName
ldapsearch -x -H ldap://10.10.10.10 -b "DC=corp,DC=local" -s sub "(objectClass=*)" | head -50
```

With an account:

```bash
ldapsearch -x -LLL -H ldap://10.10.10.10 -D 'user@corp.local' -W -b "DC=corp,DC=local" \
  "(objectClass=user)" sAMAccountName description info
```

The same questions through NetExec:

```bash
nxc ldap 10.10.10.10 -u user -p 'password' --users
nxc ldap 10.10.10.10 -u user -p 'password' --kerberoasting spn.txt
nxc ldap 10.10.10.10 -u user -p 'password' --asreproast asrep.txt
nxc ldap 10.10.10.10 -u user -p 'password' --find-delegation
nxc ldap 10.10.10.10 -u user -p 'password' -M laps
nxc ldap 10.10.10.10 -u user -p 'password' --gmsa
```

## How it works

A directory is a tree. The **base** is the starting point of a search, and is built from the domain: `corp.local` gives `DC=corp,DC=local`. The **DN** is the full path of an object, read from left to right.

### Active Directory or OpenLDAP?

| | Active Directory | OpenLDAP |
|---|---|---|
| Sign | `dnsHostName`, `DC=` contexts, ports 3268 and 3269 | `uid=`, `ou=people`, `posixAccount` |
| Login name | `user@corp.local` | the full DN |
| Anonymous reading | almost nothing, by default | depends on the configuration |
| Worth looking for | groups, delegation, SPNs, LAPS | `userPassword`, home directories |

This difference causes most "invalid credentials" errors with a correct password. On OpenLDAP:

```bash
ldapsearch -x -LLL -H ldap://10.10.10.20 -D 'uid=user,ou=people,dc=corp,dc=local' -W \
  -b "dc=corp,dc=local" "(objectClass=posixAccount)"
```

### What deserves attention

| Attribute | Why |
|---|---|
| `description`, `info`, `comment` | passwords left by administrators, readable by everyone |
| `servicePrincipalName` on a user | [Kerberoasting](/posts/kerberoasting-and-as-rep-roasting/) |
| `msDS-AllowedToDelegateTo` | [delegation](/posts/kerberos-delegation-three-types/) |
| `ms-Mcs-AdmPwd`, `msLAPS-Password` | local administrator password, if your account may read it |
| `ms-DS-MachineAccountQuota` | can you create machine accounts? |

### Reading a bit filter

`userAccountControl` holds several yes/no settings in a single number. This filter asks for accounts where one precise bit is on, here "no pre-authentication":

```text
(userAccountControl:1.2.840.113556.1.4.803:=4194304)
```

Replace the number with `32` (password not required), `524288` (unconstrained delegation) or `2` (disabled account).

## Common mistakes

- **Forgetting `-x`.** Without it, the tool tries another kind of authentication and fails with an obscure message.
- **Concluding from an empty result.** An anonymous connection may be accepted and shown nothing. Compare with the root query.
- **Searching only one domain.** Port 3268 answers for the whole forest, but with fewer attributes.
- **Typing the password with `-w`.** It stays in the shell history. `-W` asks for it.

## Detection and mitigation

- Refuse anonymous connections on OpenLDAP, and require encryption for logins.
- Search description fields for passwords regularly: it is a one-line query, for you too.
- Check who can read LAPS passwords and gMSA secrets.
- On controllers, require LDAP signing and channel binding, and watch for accounts that read the whole directory in a few seconds.

## References

- [ldapsearch manual](https://www.openldap.org/software/man.cgi?query=ldapsearch)
- [userAccountControl flags (Microsoft)](https://learn.microsoft.com/troubleshoot/windows-server/active-directory/useraccountcontrol-manipulate-account-properties)
- [MITRE ATT&CK T1087.002: Domain Account Discovery](https://attack.mitre.org/techniques/T1087/002/)
