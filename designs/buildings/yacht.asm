partdown 3
assembly "Yacht" {
  use cream_part = part("yacht_cream.part")
  use hull_part = part("yacht_hull.part")
  use mustard_part = part("yacht_mustard.part")
  use wood_part = part("yacht_wood.part")
  joint hull_joint = fixed(cream_part.base, hull_part.base, same_way: true)
  joint mustard_joint = fixed(cream_part.base, mustard_part.base, same_way: true)
  joint wood_joint = fixed(cream_part.base, wood_part.base, same_way: true)
}
