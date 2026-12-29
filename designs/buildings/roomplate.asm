partdown 3
assembly "Room plate" {
  use brass_part = part("roomplate_brass.part")
  use wood_part = part("roomplate_wood.part")
  joint wood_joint = fixed(brass_part.base, wood_part.base, same_way: true)
}
