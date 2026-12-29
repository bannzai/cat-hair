partdown 3
assembly "Key board" {
  use panel_part = part("keyboard_panel.part")
  use plate_part = part("keyboard_plate.part")
  use wood_part = part("keyboard_wood.part")
  joint plate_joint = fixed(panel_part.base, plate_part.base, same_way: true)
  joint wood_joint = fixed(panel_part.base, wood_part.base, same_way: true)
}
