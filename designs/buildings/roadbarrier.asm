partdown 3
assembly "Road barrier" {
  use coral_part = part("roadbarrier_coral.part")
  use cream_part = part("roadbarrier_cream.part")
  use foot_part = part("roadbarrier_foot.part")
  joint cream_joint = fixed(coral_part.base, cream_part.base, same_way: true)
  joint foot_joint = fixed(coral_part.base, foot_part.base, same_way: true)
}
