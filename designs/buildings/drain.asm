partdown 3
assembly "Drain" {
  use dark_part = part("drain_dark.part")
  use grate_part = part("drain_grate.part")
  use rim_part = part("drain_rim.part")
  joint grate_joint = fixed(dark_part.base, grate_part.base, same_way: true)
  joint rim_joint = fixed(dark_part.base, rim_part.base, same_way: true)
}
