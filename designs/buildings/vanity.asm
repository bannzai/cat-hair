partdown 3
assembly "Vanity mirror" {
  use brass_part = part("vanity_brass.part")
  use bulb_part = part("vanity_bulb.part")
  use glass_part = part("vanity_glass.part")
  use shine_part = part("vanity_shine.part")
  use wood_part = part("vanity_wood.part")
  joint bulb_joint = fixed(brass_part.base, bulb_part.base, same_way: true)
  joint glass_joint = fixed(brass_part.base, glass_part.base, same_way: true)
  joint shine_joint = fixed(brass_part.base, shine_part.base, same_way: true)
  joint wood_joint = fixed(brass_part.base, wood_part.base, same_way: true)
}
