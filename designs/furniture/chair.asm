partdown 3
assembly "Chair" {
  use cloth_part = part("chair_cloth.part")
  use piping_part = part("chair_piping.part")
  use frame_part = part("chair_frame.part")
  use legs_part = part("chair_legs.part")
  use brass_part = part("chair_brass.part")
  joint piping_joint = fixed(cloth_part.base, piping_part.base, same_way: true)
  joint frame_joint = fixed(cloth_part.base, frame_part.base, same_way: true)
  joint legs_joint = fixed(cloth_part.base, legs_part.base, same_way: true)
  joint brass_joint = fixed(cloth_part.base, brass_part.base, same_way: true)
}
