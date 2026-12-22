# frozen_string_literal: true

# A post whose first category is a section of _data/notes.yml is a note, not an article:
#   note: true    used by the menu, the breadcrumb and the list of categories
#   hidden: true  keeps it out of the Articles page and its pagination
# It stays on its section page, in the search, the tags, the feed and the sitemap.
Jekyll::Hooks.register :site, :post_read do |site|
  sections = (site.data["notes"] || []).map { |section| section["category"] }

  site.posts.docs.each do |post|
    next unless sections.include?(Array(post.data["categories"]).first)

    post.data["note"] = true
    post.data["hidden"] = true
    post.data.delete("pin") # a pinned post is listed even when hidden
  end
end
