partdown 3
assembly "Wall lamp" {
  use brass_part = part("walllamp_brass.part")
  use globe_part = part("walllamp_globe.part")
  joint globe_joint = fixed(brass_part.base, globe_part.base, same_way: true)
}
