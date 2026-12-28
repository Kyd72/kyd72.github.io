# CLAUDE.md — working on this blog

This repository is the personal blog of Francky Accrombessi, published with GitHub Pages at https://blog.truemd5.cc.

## Stack

- Jekyll with the `jekyll-theme-chirpy` gem (7.6) and `jekyll-polyglot` for the two languages.
- Built and deployed by `.github/workflows/pages-deploy.yml` on every push to `main`. Pull requests are built and tested but not deployed.

## Two languages

- English is the default language, served at the root. French is served under `/fr/`.
- Every page and post exists as two files with the same `permalink` and a different `lang` (`en` or `fr`). A page with no French file falls back to English.
- Posts: the English file gets its URL from its file name; the French file sets `permalink:` to that same URL.
- Notes are not articles: a post whose first category is a section of `_data/notes.yml` is marked as a note by `_plugins/notes-hook.rb`. It is left out of the Articles page and its categories, and belongs to Notes in the menu and the breadcrumb.
- Categories and tags: use the same names (in English) in both language versions of a post. The language switch links each category and tag page to its counterpart, and the build fails if that page does not exist.
- Tabs: `_tabs/<name>.md` (English) and `_tabs/<name>-fr.md` (French, with `permalink: /<name>/` and a French `title`).
- Other pages (not in the menu) live in `pages/`, with `layout: page`, the same `permalink` in both languages and a `lang`.
- Interface strings: `_data/locales/fr.yml` (copied from the theme's `fr-FR.yml`), plus `_data/site_text.yml` for the tagline.
- The home page (`/`) is the About page: `pages/home.md` and `pages/home-fr.md`. The list of posts is at `/articles/` (`articles/index.html`, with `paginate_path` in `_config.yml`). `/about/` only redirects to `/`.
- No Categories, Tags or Archives tab: `/categories/` and `/archives/` redirect to `/articles/`. The first-level categories are listed above the posts on the Articles page (`_includes/post-categories.html`, called from `_layouts/home.html`, a copy of the theme layout with that one line added: re-copy it when upgrading the theme). The tags are in a menu under the search bar (`_includes/trending-tags.html`, which replaces the theme's trending tags) and on `/tags/` (`pages/tags.md`, not in the menu).
- `_includes/lang.html`, `_includes/sidebar.html`, `_includes/topbar.html`, `_includes/search-loader.html`, `_includes/trending-tags.html` and `_includes/metadata-hook.html` override the theme. `sidebar.html` is a copy of the theme file with a localized tagline, the certifications held under the name (grouped by the `group` of `_data/certifications.yml`) and a language switch: re-copy it when upgrading the theme.
- Look: the "Terminal" style is the last block of `assets/css/jekyll-theme-chirpy.scss` (colours for light and dark, headings in JetBrains Mono, text in IBM Plex Sans). The fonts are hosted in `assets/fonts/`, with their licences. Check every visual change in both modes.
- No offline cache: `pwa.cache.enabled` is `false`, because the theme's service worker stores server errors and old pages. `assets/js/dist/sw.min.js` replaces it and cleans the browsers of past visitors: keep it, and do not turn the cache back on.
- Sitemap: `sitemap.xml` at the root replaces the one of `jekyll-sitemap` and lists every page in both languages (`sitemap_prefixes` in `_config.yml`).
- Search: `search.json` at the root is built once per language (`/search.json`, `/fr/search.json`) and `_includes/search-loader.html` (copied from the theme) loads the one of the current language. The theme's own `/assets/js/data/search.json` is English only and no longer used.

## Content rules

- Never publish client names, employer details, exam content (OSCP, CRTO, COAE or any other), course exercise solutions or walkthroughs of course labs.
- Walkthroughs are published only for machines whose platform allows write-ups (for example, retired Hack The Box machines), never for an active machine. They go in the `Walkthroughs` section, with the platform as second category and tags for the track (`oscp`, `crto`, `coae`, `ai-security`).
- Notes built from the author's raw notes are rewritten, not pasted: no named machine, no credential or hash from a lab, nothing taken from a paid or registered course (Hack The Box Academy included), generic names and addresses only (`corp.local`, `10.10.10.10`). Each offensive note ends with detection and mitigation.
- tmd5-0 is a private repository: describe its design, do not paste its code or configuration.
- State limits honestly. No claim without something to back it.
- Sections: the Notes tab (categories `AI Security`, `OSCP Notes`, `Cloud Security`, `Mobile Security`, `CRTO Notes`, `COAE Notes`, `Walkthroughs`), `tmd5-0` (category), the Projects tab, the Tools & PoC tab and the About page.
- Tools & PoC: custom offensive tooling and proof-of-concept exploits, hosted on the author's GitHub and presented on the blog. Authorized use and education only; no tool or PoC aimed at a specific third party. A PoC is written only for a CVE that is already public and fixed (or coordinated with the vendor), never for an undisclosed flaw, and always names the affected versions and the fix. OPSEC techniques (LOLBAS, avoiding artifacts) are published together with how to detect and mitigate them, so a page serves defenders too. The code lives in its repository; the page presents the design, install and usage. Do not paste a full weaponized exploit whose only use is abuse; present what is needed to understand, install and test.
- GRC resources (frameworks, sector guides, templates): no client or employer document, even anonymized; no text copied from a paid standard (cite the requirement number and explain it in other words); each page says what it does not cover.
- Templates: `_drafts/note-template.md` for a note, `_drafts/walkthrough-template.md` for a walkthrough, `_drafts/tool-template.md` for a tool, `_drafts/poc-template.md` for a CVE proof of concept, `_drafts/grc-template.md` for a GRC resource.
- The Notes tab (`_tabs/notes.md`, `_tabs/notes-fr.md`) is an entry page: one card per section of `_data/notes.yml`, each linking to the section page `/notes/<slug>/` (`pages/notes/<slug>.md` and `<slug>-fr.md`). A note appears in a section when its first category is the section's, and under a topic when its second category is the topic's; an empty section or topic shows "Coming soon". To add a section, add it to `_data/notes.yml` and create its two pages.
- The career path on the About page comes from `_data/career.yml` (`_includes/career-timeline.html`): one step per position, no dates on past steps, no school or employer names. An employer is described by its kind only (for example "major university hospital in France").
- The Projects tab (`_tabs/projects.md`, `_tabs/projects-fr.md`) is an entry page too: one card per project of `_data/projects.yml`, each linking to `/projects/<slug>/` (`pages/projects/<slug>.md` and `<slug>-fr.md`).
- The Tools & PoC tab (`_tabs/tools.md`, `_tabs/tools-fr.md`) is an entry page with three levels, all fed by `_data/tools.yml`: one card per section (`custom-tools`, `poc`, `grc`), each linking to its page `/tools/<section>/` (`pages/tools/<section>.md` and `<section>-fr.md`), where each item links to its own page `/tools/<section>/<slug>/` (`pages/tools/<section>/<slug>.md` and `<slug>-fr.md`). The `grc` section groups its items by topic (`frameworks`, `sectors`, `templates`). An empty section or topic shows "Coming soon". To add an item, create its two pages from the matching template and add it to `items`.

## With every change

Nothing here is optional: a change is finished only when everything that depends on it is up to date.

- Both languages: every new or changed page, post, tab, data label and interface string gets its English and its French version in the same change.
- Generated, never edited by hand: `sitemap.xml` (every page whose URL ends with `/`, in both languages), the two `search.json`, the feed, and the category and tag pages. After adding a page, check it is in `_site/sitemap.xml` with its `/fr/` address; a page that must stay out sets `sitemap: false`.
- New language: add its prefix to `sitemap_prefixes` and its `hreflang` line to `sitemap.xml`.
- Lists that feed several places: a certification goes in `_data/certifications.yml` (About cards and sidebar) and, if it is a milestone, in `_data/career.yml`; a notes section or topic in `_data/notes.yml` plus its two pages; a project in `_data/projects.yml` plus its two pages; a tool, PoC or GRC resource in `_data/tools.yml` plus its two pages.
- Menu: a new tab needs its `order`, its icon and its name in `_data/locales/en.yml` and `fr.yml`, under two keys: its file name and its title in lower case. Without the second one, the browser title of the page is empty (check `<title>` in `_site`).
- Text that repeats: the tagline (`_config.yml` and `_data/site_text.yml`), the site `description` and the first paragraph of the home page must keep saying the same thing.
- A new URL or a moved page: update the links to it and leave a redirect at the old address (see `pages/*-redirect.html`).
- This file: update it when the structure, a rule or an override changes.
- Before pushing: `JEKYLL_ENV=production bundle exec jekyll b`, then `LC_ALL=C.UTF-8 bundle exec htmlproofer _site --disable-external` (without a UTF-8 locale it skips the pages and still reports success: check the "Ran on N files" line), then look at the changed pages in light and dark, on desktop and phone width.
- After publishing: check the Actions run. A new post can be submitted in Google Search Console (URL inspection) to be indexed sooner.

## Workflow

- Work on a branch and open a pull request. Merging to `main` publishes the site.
- Check the pull request build in the Actions tab before merging.
