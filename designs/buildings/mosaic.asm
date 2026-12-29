partdown 3
assembly "Mosaic floor" {
  use blush_part = part("mosaic_blush.part")
  use cream_part = part("mosaic_cream.part")
  use grout_part = part("mosaic_grout.part")
  joint cream_joint = fixed(blush_part.base, cream_part.base, same_way: true)
  joint grout_joint = fixed(blush_part.base, grout_part.base, same_way: true)
}
