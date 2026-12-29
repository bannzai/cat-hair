partdown 3
assembly "seatskyroller" {
  use berry_part = part("seatskyroller_berry.part")
  use brass_part = part("seatskyroller_brass.part")
  use coral_part = part("seatskyroller_coral.part")
  use cream_part = part("seatskyroller_cream.part")
  use navy_part = part("seatskyroller_navy.part")
  use rubber_part = part("seatskyroller_rubber.part")
  joint brass_joint = fixed(berry_part.base, brass_part.base, same_way: true)
  joint coral_joint = fixed(berry_part.base, coral_part.base, same_way: true)
  joint cream_joint = fixed(berry_part.base, cream_part.base, same_way: true)
  joint navy_joint = fixed(berry_part.base, navy_part.base, same_way: true)
  joint rubber_joint = fixed(berry_part.base, rubber_part.base, same_way: true)
}
