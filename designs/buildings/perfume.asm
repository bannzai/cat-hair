partdown 3
assembly "Perfume bottle" {
  use brass_part = part("perfume_brass.part")
  use glass_part = part("perfume_glass.part")
  joint glass_joint = fixed(brass_part.base, glass_part.base, same_way: true)
}
