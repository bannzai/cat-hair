partdown 3
assembly "traderhood" {
  use cape_part = part("traderhood_cape.part")
  use knit_part = part("traderhood_knit.part")
  joint knit_joint = fixed(cape_part.base, knit_part.base, same_way: true)
}
