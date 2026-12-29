partdown 3
assembly "seatboat" {
  use brass_part = part("seatboat_brass.part")
  use clothcoral_part = part("seatboat_clothcoral.part")
  use clothcream_part = part("seatboat_clothcream.part")
  use coral_part = part("seatboat_coral.part")
  use cream_part = part("seatboat_cream.part")
  use honey_part = part("seatboat_honey.part")
  use rubber_part = part("seatboat_rubber.part")
  use walnut_part = part("seatboat_walnut.part")
  joint clothcoral_joint = fixed(brass_part.base, clothcoral_part.base, same_way: true)
  joint clothcream_joint = fixed(brass_part.base, clothcream_part.base, same_way: true)
  joint coral_joint = fixed(brass_part.base, coral_part.base, same_way: true)
  joint cream_joint = fixed(brass_part.base, cream_part.base, same_way: true)
  joint honey_joint = fixed(brass_part.base, honey_part.base, same_way: true)
  joint rubber_joint = fixed(brass_part.base, rubber_part.base, same_way: true)
  joint walnut_joint = fixed(brass_part.base, walnut_part.base, same_way: true)
}
