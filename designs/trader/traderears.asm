partdown 3
assembly "traderears" {
  use cape_part = part("traderears_cape.part")
  use lining_part = part("traderears_lining.part")
  joint lining_joint = fixed(cape_part.base, lining_part.base, same_way: true)
}
