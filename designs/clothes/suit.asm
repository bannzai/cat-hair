partdown 3
assembly "Jacket" {
  use cloth_part = part("suit_cloth.part")
  use shirt_part = part("suit_shirt.part")
  use trim_part = part("suit_trim.part")
  joint shirt_joint = fixed(cloth_part.base, shirt_part.base, same_way: true)
  joint trim_joint = fixed(cloth_part.base, trim_part.base, same_way: true)
}
