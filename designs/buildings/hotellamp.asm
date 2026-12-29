partdown 3
assembly "Hotel ceiling lamp" {
  use brass_part = part("hotellamp_brass.part")
  use cream_part = part("hotellamp_cream.part")
  use shade_part = part("hotellamp_shade.part")
  use trim_part = part("hotellamp_trim.part")
  joint cream_joint = fixed(brass_part.base, cream_part.base, same_way: true)
  joint shade_joint = fixed(brass_part.base, shade_part.base, same_way: true)
  joint trim_joint = fixed(brass_part.base, trim_part.base, same_way: true)
}
