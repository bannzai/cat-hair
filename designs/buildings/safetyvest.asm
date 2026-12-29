partdown 3
assembly "Safety vest" {
  use band_part = part("safetyvest_band.part")
  use brass_part = part("safetyvest_brass.part")
  use cloth_part = part("safetyvest_cloth.part")
  joint brass_joint = fixed(band_part.base, brass_part.base, same_way: true)
  joint cloth_joint = fixed(band_part.base, cloth_part.base, same_way: true)
}
