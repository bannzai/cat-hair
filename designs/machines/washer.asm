partdown 3
assembly "washer" {
  use brass_part = part("washer_brass.part")
  use cream_part = part("washer_cream.part")
  use glass_part = part("washer_glass.part")
  use glow_part = part("washer_glow.part")
  use linencream_part = part("washer_linencream.part")
  use linenrose_part = part("washer_linenrose.part")
  use teal_part = part("washer_teal.part")
  joint cream_joint = fixed(brass_part.base, cream_part.base, same_way: true)
  joint glass_joint = fixed(brass_part.base, glass_part.base, same_way: true)
  joint glow_joint = fixed(brass_part.base, glow_part.base, same_way: true)
  joint linencream_joint = fixed(brass_part.base, linencream_part.base, same_way: true)
  joint linenrose_joint = fixed(brass_part.base, linenrose_part.base, same_way: true)
  joint teal_joint = fixed(brass_part.base, teal_part.base, same_way: true)
}
