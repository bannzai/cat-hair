partdown 3
assembly "net" {
  use brass_part = part("net_brass.part")
  use cord_part = part("net_cord.part")
  joint cord_joint = fixed(brass_part.base, cord_part.base, same_way: true)
}
