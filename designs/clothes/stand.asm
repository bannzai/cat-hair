partdown 3
assembly "Garment stand" {
  use bar_part = part("stand_bar.part")
  use base_part = part("stand_base.part")
  use pole_part = part("stand_pole.part")
  joint base_joint = fixed(bar_part.base, base_part.base, same_way: true)
  joint pole_joint = fixed(bar_part.base, pole_part.base, same_way: true)
}
