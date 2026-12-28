partdown 3
assembly "Sofa" {
  use cloth_part = part("sofa_cloth.part")
  use piping_part = part("sofa_piping.part")
  use frame_part = part("sofa_frame.part")
  use brass_part = part("sofa_brass.part")
  joint piping_joint = fixed(cloth_part.base, piping_part.base, same_way: true)
  joint frame_joint = fixed(cloth_part.base, frame_part.base, same_way: true)
  joint brass_joint = fixed(cloth_part.base, brass_part.base, same_way: true)
}
