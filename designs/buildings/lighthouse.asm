partdown 3
assembly "Lighthouse" {
  use coral_part = part("lighthouse_coral.part")
  use cream_part = part("lighthouse_cream.part")
  use glass_part = part("lighthouse_glass.part")
  use navy_part = part("lighthouse_navy.part")
  use wood_part = part("lighthouse_wood.part")
  joint cream_joint = fixed(coral_part.base, cream_part.base, same_way: true)
  joint glass_joint = fixed(coral_part.base, glass_part.base, same_way: true)
  joint navy_joint = fixed(coral_part.base, navy_part.base, same_way: true)
  joint wood_joint = fixed(coral_part.base, wood_part.base, same_way: true)
}
