partdown 3
assembly "seatsweeper" {
  use blue_part = part("seatsweeper_blue.part")
  use bristle_part = part("seatsweeper_bristle.part")
  use coral_part = part("seatsweeper_coral.part")
  use cream_part = part("seatsweeper_cream.part")
  use lamp_part = part("seatsweeper_lamp.part")
  use leaf_part = part("seatsweeper_leaf.part")
  use mustard_part = part("seatsweeper_mustard.part")
  use rubber_part = part("seatsweeper_rubber.part")
  joint bristle_joint = fixed(blue_part.base, bristle_part.base, same_way: true)
  joint coral_joint = fixed(blue_part.base, coral_part.base, same_way: true)
  joint cream_joint = fixed(blue_part.base, cream_part.base, same_way: true)
  joint lamp_joint = fixed(blue_part.base, lamp_part.base, same_way: true)
  joint leaf_joint = fixed(blue_part.base, leaf_part.base, same_way: true)
  joint mustard_joint = fixed(blue_part.base, mustard_part.base, same_way: true)
  joint rubber_joint = fixed(blue_part.base, rubber_part.base, same_way: true)
}
