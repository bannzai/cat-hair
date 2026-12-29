partdown 3
assembly "roll" {
  use edge_part = part("roll_edge.part")
  use rubber_part = part("roll_rubber.part")
  use sheet_part = part("roll_sheet.part")
  use steel_part = part("roll_steel.part")
  joint rubber_joint = fixed(edge_part.base, rubber_part.base, same_way: true)
  joint sheet_joint = fixed(edge_part.base, sheet_part.base, same_way: true)
  joint steel_joint = fixed(edge_part.base, steel_part.base, same_way: true)
}
