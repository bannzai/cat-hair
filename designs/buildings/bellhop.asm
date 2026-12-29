partdown 3
assembly "Bellhop uniform" {
  use brass_part = part("bellhop_brass.part")
  use cloth_part = part("bellhop_cloth.part")
  joint cloth_joint = fixed(brass_part.base, cloth_part.base, same_way: true)
}
