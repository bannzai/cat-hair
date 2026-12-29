partdown 3
assembly "rollerhandle" {
  use rubber_part = part("rollerhandle_rubber.part")
  use steel_part = part("rollerhandle_steel.part")
  joint steel_joint = fixed(rubber_part.base, steel_part.base, same_way: true)
}
