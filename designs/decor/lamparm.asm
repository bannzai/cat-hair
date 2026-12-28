partdown 3
assembly "Ceiling lamp arm" {
  use brass_part = part("lamparm_brass.part")
  use globe_part = part("lamparm_globe.part")
  joint globe_joint = fixed(brass_part.base, globe_part.base, same_way: true)
}
