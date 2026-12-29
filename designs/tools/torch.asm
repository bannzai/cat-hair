partdown 3
assembly "torch" {
  use brass_part = part("torch_brass.part")
  use glass_part = part("torch_glass.part")
  use rubber_part = part("torch_rubber.part")
  joint glass_joint = fixed(brass_part.base, glass_part.base, same_way: true)
  joint rubber_joint = fixed(brass_part.base, rubber_part.base, same_way: true)
}
