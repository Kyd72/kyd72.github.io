---
lang: en
title: "File upload: find which check fails"
date: 2026-12-27 09:30:00 +0100
categories: [OSCP Notes, Web]
tags: [oscp, web, file-upload]
description: "Test extension, type and content one at a time, find where the file lands, and know why it runs or not."
---

## When to use this

Whenever an application accepts a file: avatar, attachment, import, theme or plugin. Two questions decide everything: can I choose the extension, and does the server execute what is in that folder?

## Quick commands

Start with a harmless probe. If the page shows `1337`, the server runs PHP there:

```bash
printf '<?php echo 7*191; ?>' > probe.php
curl -s -F 'file=@probe.php;type=image/png' http://10.10.10.10/upload.php
curl -s http://10.10.10.10/uploads/probe.php
```

Then change one thing at a time in the file name:

```text
probe.php
probe.phtml
probe.pHp
probe.php.png
probe.png.php
probe.php5
probe.phar
```

And in the content, when the application checks what the file looks like:

```bash
printf 'GIF89a<?php echo 7*191; ?>' > probe.gif
exiftool -Comment='<?php echo 7*191; ?>' photo.jpg -o probe.jpg
```

## How it works

An application usually combines several checks, and each fails in its own way. Changing everything at once hides which one blocks you.

| Check | How to recognize it | What to try |
|---|---|---|
| JavaScript only | refused with no request sent | send the request directly |
| `Content-Type` | accepted when only the header changes | declare an image type |
| Forbidden extensions | `.php` refused, unknown ones accepted | other extensions the server runs |
| Allowed extensions | everything unknown refused | double extension, server configuration |
| Magic bytes | refused unless the start looks like an image | `GIF89a`, or a comment in a real image |
| Image re-encoded | the comment disappears | another vector: the content is rebuilt |

Knowing the extension list matters more than the trick: `.phtml` runs on many Apache configurations, `.php5` only on some, and `shell.php.png` only when the server is badly configured.

### When only images are accepted

- **Apache with `AllowOverride`**: a `.htaccess` file accepted in the upload folder can declare that images are PHP:

```apache
AddType application/x-httpd-php .png
```

- **A file inclusion elsewhere** in the site runs the PHP hidden in a valid image, whatever its extension. See [the note on file inclusion](/posts/file-inclusion-from-reading-to-execution/).
- **An SVG** is XML and can contain a script: this gives a stored XSS, not code on the server.

### Finding the file

Look at the page that displays it, then at the response to the upload. If the name is changed, the source code or a predictable pattern (date, hash of the name) may give it. A file you cannot reach again is worth nothing on its own.

## Common mistakes

- **Uploading a full shell first.** A probe tells you the same thing without triggering the antivirus.
- **Using PHP everywhere.** IIS expects `.aspx`, Tomcat a `.war`.
- **Reading the source as a success.** If the browser shows your PHP code, the file is there but the folder does not run it.
- **Leaving files behind.** Note each upload and delete it at the end.

## Detection and mitigation

- Allow a short list of extensions, rename files with a random name, and store them outside the web root or on a separate domain.
- Disable script execution and `AllowOverride` in the upload folder. This single rule stops most cases.
- Re-encode images, and keep the processing libraries up to date.
- Alert on script extensions in upload folders, and on a web server process that starts a shell.

## References

- [OWASP File Upload Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/File_Upload_Cheat_Sheet.html)
- [CWE-434: Unrestricted Upload](https://cwe.mitre.org/data/definitions/434.html)
- [MITRE ATT&CK T1505.003: Web Shell](https://attack.mitre.org/techniques/T1505/003/)
