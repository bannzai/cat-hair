partdown 3
assembly "Luggage rack" {
  use brass_part = part("luggagerack_brass.part")
  use red_part = part("luggagerack_red.part")
  use teal_part = part("luggagerack_teal.part")
  use wood_part = part("luggagerack_wood.part")
  joint red_joint = fixed(brass_part.base, red_part.base, same_way: true)
  joint teal_joint = fixed(brass_part.base, teal_part.base, same_way: true)
  joint wood_joint = fixed(brass_part.base, wood_part.base, same_way: true)
}
