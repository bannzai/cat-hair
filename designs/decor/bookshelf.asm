partdown 3
assembly "Bookcase" {
  use back_part = part("bookshelf_back.part")
  use post_part = part("bookshelf_post.part")
  use wood_part = part("bookshelf_wood.part")
  joint post_joint = fixed(back_part.base, post_part.base, same_way: true)
  joint wood_joint = fixed(back_part.base, wood_part.base, same_way: true)
}
