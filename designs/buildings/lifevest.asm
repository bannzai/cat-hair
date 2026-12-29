partdown 3
assembly "Life vest" {
  use belt_part = part("lifevest_belt.part")
  use brass_part = part("lifevest_brass.part")
  use cloth_part = part("lifevest_cloth.part")
  joint brass_joint = fixed(belt_part.base, brass_part.base, same_way: true)
  joint cloth_joint = fixed(belt_part.base, cloth_part.base, same_way: true)
}
