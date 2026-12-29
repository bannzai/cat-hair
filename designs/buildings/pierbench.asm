partdown 3
assembly "Pier bench" {
  use coral_part = part("pierbench_coral.part")
  use cream_part = part("pierbench_cream.part")
  use dark_part = part("pierbench_dark.part")
  use wood_part = part("pierbench_wood.part")
  joint cream_joint = fixed(coral_part.base, cream_part.base, same_way: true)
  joint dark_joint = fixed(coral_part.base, dark_part.base, same_way: true)
  joint wood_joint = fixed(coral_part.base, wood_part.base, same_way: true)
}
