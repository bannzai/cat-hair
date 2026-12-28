partdown 3
assembly "Book" {
  use brass_part = part("book_brass.part")
  use cover_part = part("book_cover.part")
  use pages_part = part("book_pages.part")
  joint cover_joint = fixed(brass_part.base, cover_part.base, same_way: true)
  joint pages_joint = fixed(brass_part.base, pages_part.base, same_way: true)
}
