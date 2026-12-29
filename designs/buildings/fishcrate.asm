partdown 3
assembly "Fish crate" {
  use leg_part = part("fishcrate_leg.part")
  use rope_part = part("fishcrate_rope.part")
  use wood_part = part("fishcrate_wood.part")
  joint rope_joint = fixed(leg_part.base, rope_part.base, same_way: true)
  joint wood_joint = fixed(leg_part.base, wood_part.base, same_way: true)
}
