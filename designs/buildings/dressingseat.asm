partdown 3
assembly "Dressing chair" {
  use brass_part = part("dressingseat_brass.part")
  use ear_part = part("dressingseat_ear.part")
  joint ear_joint = fixed(brass_part.base, ear_part.base, same_way: true)
}
