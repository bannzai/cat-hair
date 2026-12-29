partdown 3
assembly "Drying rack" {
  use dark_part = part("dryingrack_dark.part")
  use rope_part = part("dryingrack_rope.part")
  use wood_part = part("dryingrack_wood.part")
  joint rope_joint = fixed(dark_part.base, rope_part.base, same_way: true)
  joint wood_joint = fixed(dark_part.base, wood_part.base, same_way: true)
}
