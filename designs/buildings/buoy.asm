partdown 3
assembly "Buoy" {
  use coral_part = part("buoy_coral.part")
  use cream_part = part("buoy_cream.part")
  joint cream_joint = fixed(coral_part.base, cream_part.base, same_way: true)
}
