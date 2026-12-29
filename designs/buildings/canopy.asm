partdown 3
assembly "Bed canopy" {
  use brass_part = part("canopy_brass.part")
  use cloth_part = part("canopy_cloth.part")
  joint cloth_joint = fixed(brass_part.base, cloth_part.base, same_way: true)
}
