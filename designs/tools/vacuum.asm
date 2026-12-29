partdown 3
assembly "vacuum" {
  use body_part = part("vacuum_body.part")
  use rubber_part = part("vacuum_rubber.part")
  use steel_part = part("vacuum_steel.part")
  joint rubber_joint = fixed(body_part.base, rubber_part.base, same_way: true)
  joint steel_joint = fixed(body_part.base, steel_part.base, same_way: true)
}
