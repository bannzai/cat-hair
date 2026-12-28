partdown 3
assembly "Plate rack" {
  use back_part = part("rack_back.part")
  use post_part = part("rack_post.part")
  use wood_part = part("rack_wood.part")
  joint post_joint = fixed(back_part.base, post_part.base, same_way: true)
  joint wood_joint = fixed(back_part.base, wood_part.base, same_way: true)
}
