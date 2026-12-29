partdown 3
assembly "wagon" {
  use brass_part = part("wagon_brass.part")
  use canvas_part = part("wagon_canvas.part")
  use cream_part = part("wagon_cream.part")
  use linencream_part = part("wagon_linencream.part")
  use linenrose_part = part("wagon_linenrose.part")
  use linenteal_part = part("wagon_linenteal.part")
  use rubber_part = part("wagon_rubber.part")
  joint canvas_joint = fixed(brass_part.base, canvas_part.base, same_way: true)
  joint cream_joint = fixed(brass_part.base, cream_part.base, same_way: true)
  joint linencream_joint = fixed(brass_part.base, linencream_part.base, same_way: true)
  joint linenrose_joint = fixed(brass_part.base, linenrose_part.base, same_way: true)
  joint linenteal_joint = fixed(brass_part.base, linenteal_part.base, same_way: true)
  joint rubber_joint = fixed(brass_part.base, rubber_part.base, same_way: true)
}
