partdown 3
assembly "Sideboard" {
  use top_part = part("sideboard_top.part")
  use cabinet_part = part("sideboard_cabinet.part")
  use drawer_part = part("sideboard_drawer.part")
  use legs_part = part("sideboard_legs.part")
  use brass_part = part("sideboard_brass.part")
  joint cabinet_joint = fixed(top_part.base, cabinet_part.base, same_way: true)
  joint drawer_joint = fixed(top_part.base, drawer_part.base, same_way: true)
  joint legs_joint = fixed(top_part.base, legs_part.base, same_way: true)
  joint brass_joint = fixed(top_part.base, brass_part.base, same_way: true)
}
