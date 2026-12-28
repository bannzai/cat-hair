partdown 3
assembly "Window" {
  use brass_part = part("window_brass.part")
  use cloth_part = part("window_cloth.part")
  use post_part = part("window_post.part")
  use wood_part = part("window_wood.part")
  joint cloth_joint = fixed(brass_part.base, cloth_part.base, same_way: true)
  joint post_joint = fixed(brass_part.base, post_part.base, same_way: true)
  joint wood_joint = fixed(brass_part.base, wood_part.base, same_way: true)
}
