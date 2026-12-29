partdown 3
assembly "Linen cart" {
  use brass_part = part("linencart_brass.part")
  use cloth_part = part("linencart_cloth.part")
  use rose_part = part("linencart_rose.part")
  use towel_part = part("linencart_towel.part")
  use wood_part = part("linencart_wood.part")
  joint cloth_joint = fixed(brass_part.base, cloth_part.base, same_way: true)
  joint rose_joint = fixed(brass_part.base, rose_part.base, same_way: true)
  joint towel_joint = fixed(brass_part.base, towel_part.base, same_way: true)
  joint wood_joint = fixed(brass_part.base, wood_part.base, same_way: true)
}
