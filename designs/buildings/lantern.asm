partdown 3
assembly "Lamp post" {
  use glass_part = part("lantern_glass.part")
  use post_part = part("lantern_post.part")
  joint post_joint = fixed(glass_part.base, post_part.base, same_way: true)
}
