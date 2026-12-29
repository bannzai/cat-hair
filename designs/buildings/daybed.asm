partdown 3
assembly "Daybed" {
  use blanket_part = part("daybed_blanket.part")
  use brass_part = part("daybed_brass.part")
  use linen_part = part("daybed_linen.part")
  use velvet_part = part("daybed_velvet.part")
  use wood_part = part("daybed_wood.part")
  joint brass_joint = fixed(blanket_part.base, brass_part.base, same_way: true)
  joint linen_joint = fixed(blanket_part.base, linen_part.base, same_way: true)
  joint velvet_joint = fixed(blanket_part.base, velvet_part.base, same_way: true)
  joint wood_joint = fixed(blanket_part.base, wood_part.base, same_way: true)
}
