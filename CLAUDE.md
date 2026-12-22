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
- Other pages (not in the menu) live in `pages/`, with `layout: page`, the same `permalink` in both languages and a `lang`.
- Interface strings: `_data/locales/fr.yml` (copied from the theme's `fr-FR.yml`), plus `_data/site_text.yml` for the tagline.
- The home page (`/`) is the About page: `pages/home.md` and `pages/home-fr.md`. The list of posts is at `/articles/` (`articles/index.html`, with `paginate_path` in `_config.yml`). `/about/` only redirects to `/`.
- `_includes/lang.html`, `_includes/sidebar.html`, `_includes/topbar.html`, `_includes/search-loader.html` and `_includes/metadata-hook.html` override the theme. `sidebar.html` is a copy of the theme file with a localized tagline, the certifications held under the name (grouped by the `group` of `_data/certifications.yml`) and a language switch: re-copy it when upgrading the theme.
- Look: the "Terminal" style is the last block of `assets/css/jekyll-theme-chirpy.scss` (colours for light and dark, headings in JetBrains Mono, text in IBM Plex Sans). The fonts are hosted in `assets/fonts/`, with their licences. Check every visual change in both modes.
- Sitemap: `sitemap.xml` at the root replaces the one of `jekyll-sitemap` and lists every page in both languages (`sitemap_prefixes` in `_config.yml`).
- Search: `search.json` at the root is built once per language (`/search.json`, `/fr/search.json`) and `_includes/search-loader.html` (copied from the theme) loads the one of the current language. The theme's own `/assets/js/data/search.json` is English only and no longer used.

## Content rules

- Never publish client names, employer details, exam content (OSCP, CRTO, COAE or any other), course exercise solutions or walkthroughs of course labs.
- Walkthroughs are published only for machines whose platform allows write-ups (for example, retired Hack The Box machines), never for an active machine. They go in the `Walkthroughs` section, with the platform as second category and tags for the track (`oscp`, `crto`, `coae`, `ai-security`).
- tmd5-0 is a private repository: describe its design, do not paste its code or configuration.
- State limits honestly. No claim without something to back it.
- Sections: the Notes tab (categories `AI Security`, `OSCP Notes`, `CRTO Notes`, `COAE Notes`, `Walkthroughs`), `tmd5-0` (category), plus the Projects tab and the About page.
- Templates: `_drafts/note-template.md` for a note, `_drafts/walkthrough-template.md` for a walkthrough.
- The Notes tab (`_tabs/notes.md`, `_tabs/notes-fr.md`) is an entry page: one card per section of `_data/notes.yml`, each linking to the section page `/notes/<slug>/` (`pages/notes/<slug>.md` and `<slug>-fr.md`). A note appears in a section when its first category is the section's, and under a topic when its second category is the topic's; an empty section or topic shows "Coming soon". To add a section, add it to `_data/notes.yml` and create its two pages.
- The career path on the About page comes from `_data/career.yml` (`_includes/career-timeline.html`): one step per position, no dates on past steps, no school or employer names. An employer is described by its kind only (for example "major university hospital in France").
- The Projects tab (`_tabs/projects.md`, `_tabs/projects-fr.md`) is an entry page too: one card per project of `_data/projects.yml`, each linking to `/projects/<slug>/` (`pages/projects/<slug>.md` and `<slug>-fr.md`).

## Workflow

- Work on a branch and open a pull request. Merging to `main` publishes the site.
- Check the pull request build in the Actions tab before merging.
