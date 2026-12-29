partdown 3
assembly "knitglove" {
  use cream_part = part("knitglove_cream.part")
  use knit_part = part("knitglove_knit.part")
  joint knit_joint = fixed(cream_part.base, knit_part.base, same_way: true)
}
