partdown 3
assembly "Suitcase" {
  use brass_part = part("suitcase_brass.part")
  use leather_part = part("suitcase_leather.part")
  use strap_part = part("suitcase_strap.part")
  joint leather_joint = fixed(brass_part.base, leather_part.base, same_way: true)
  joint strap_joint = fixed(brass_part.base, strap_part.base, same_way: true)
}
