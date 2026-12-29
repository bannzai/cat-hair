partdown 3
assembly "Tea pot" {
  use coral_part = part("teapot_coral.part")
  use cream_part = part("teapot_cream.part")
  joint cream_joint = fixed(coral_part.base, cream_part.base, same_way: true)
}
