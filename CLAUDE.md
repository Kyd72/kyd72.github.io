# CLAUDE.md — working on this blog

This repository is the personal blog of Francky Accrombessi, published with GitHub Pages at https://blog.truemd5.cc.

## Stack

- Jekyll with the `jekyll-theme-chirpy` gem (7.6) and `jekyll-polyglot` for the two languages.
- Built and deployed by `.github/workflows/pages-deploy.yml` on every push to `main`. Pull requests are built and tested but not deployed.

## Two languages

- English is the default language, served at the root. French is served under `/fr/`.
- Every page and post exists as two files with the same `permalink` and a different `lang` (`en` or `fr`). A page with no French file falls back to English.
- Posts: the English file gets its URL from its file name; the French file sets `permalink:` to that same URL.
- Categories and tags: use the same names (in English) in both language versions of a post. The language switch links each category and tag page to its counterpart, and the build fails if that page does not exist.
- Tabs: `_tabs/<name>.md` (English) and `_tabs/<name>-fr.md` (French, with `permalink: /<name>/` and a French `title`).
- Interface strings: `_data/locales/fr.yml` (copied from the theme's `fr-FR.yml`), plus `_data/site_text.yml` for the tagline.
- `_includes/lang.html`, `_includes/sidebar.html` and `_includes/metadata-hook.html` override the theme. `sidebar.html` is a copy of the theme file with a localized tagline, the certifications held under the name and a language switch: re-copy it when upgrading the theme.
- Known limit: the search index (`/assets/js/data/search.json`) is built for English only.

## Content rules

- Never publish client names, employer details, exam content, PEN-200 exercise solutions or lab machine walkthroughs.
- tmd5-0 is a private repository: describe its design, do not paste its code or configuration.
- State limits honestly. No claim without something to back it.
- Sections: `OSCP Notes` (category and tab), `tmd5-0` (category), plus the Projects and About tabs.
- A template for OSCP notes is in `_drafts/oscp-note-template.md`.
- The OSCP Notes tab (`_tabs/oscp-notes.md`, `_tabs/oscp-notes-fr.md`) lists the topics of `_data/oscp_topics.yml`. A note appears under a topic when its categories are `[OSCP Notes, <topic category>]`; a topic with no note shows "Coming soon".

## Workflow

- Work on a branch and open a pull request. Merging to `main` publishes the site.
- Check the pull request build in the Actions tab before merging.
