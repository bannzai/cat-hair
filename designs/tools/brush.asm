partdown 3
assembly "brush" {
  use brass_part = part("brush_brass.part")
  use bristle_part = part("brush_bristle.part")
  use rubber_part = part("brush_rubber.part")
  use wood_part = part("brush_wood.part")
  joint bristle_joint = fixed(brass_part.base, bristle_part.base, same_way: true)
  joint rubber_joint = fixed(brass_part.base, rubber_part.base, same_way: true)
  joint wood_joint = fixed(brass_part.base, wood_part.base, same_way: true)
}
