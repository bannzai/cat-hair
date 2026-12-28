partdown 3
assembly "Plate" {
  use cream_part = part("plate_cream.part")
  use glaze_part = part("plate_glaze.part")
  joint glaze_joint = fixed(cream_part.base, glaze_part.base, same_way: true)
}
