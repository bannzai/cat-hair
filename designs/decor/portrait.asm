partdown 3
assembly "Portrait" {
  use back_part = part("portrait_back.part")
  use brass_part = part("portrait_brass.part")
  use cloth_part = part("portrait_cloth.part")
  use frame_part = part("portrait_frame.part")
  use tie_part = part("portrait_tie.part")
  joint brass_joint = fixed(back_part.base, brass_part.base, same_way: true)
  joint cloth_joint = fixed(back_part.base, cloth_part.base, same_way: true)
  joint frame_joint = fixed(back_part.base, frame_part.base, same_way: true)
  joint tie_joint = fixed(back_part.base, tie_part.base, same_way: true)
}
