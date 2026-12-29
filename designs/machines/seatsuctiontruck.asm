partdown 3
assembly "seatsuctiontruck" {
  use coral_part = part("seatsuctiontruck_coral.part")
  use cream_part = part("seatsuctiontruck_cream.part")
  use ginger_part = part("seatsuctiontruck_ginger.part")
  use mustard_part = part("seatsuctiontruck_mustard.part")
  use rose_part = part("seatsuctiontruck_rose.part")
  use rubber_part = part("seatsuctiontruck_rubber.part")
  use teal_part = part("seatsuctiontruck_teal.part")
  joint cream_joint = fixed(coral_part.base, cream_part.base, same_way: true)
  joint ginger_joint = fixed(coral_part.base, ginger_part.base, same_way: true)
  joint mustard_joint = fixed(coral_part.base, mustard_part.base, same_way: true)
  joint rose_joint = fixed(coral_part.base, rose_part.base, same_way: true)
  joint rubber_joint = fixed(coral_part.base, rubber_part.base, same_way: true)
  joint teal_joint = fixed(coral_part.base, teal_part.base, same_way: true)
}
