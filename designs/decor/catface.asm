partdown 3
assembly "Cat face" {
  use coat_part = part("catface_coat.part")
  use ink_part = part("catface_ink.part")
  use pink_part = part("catface_pink.part")
  use white_part = part("catface_white.part")
  joint ink_joint = fixed(coat_part.base, ink_part.base, same_way: true)
  joint pink_joint = fixed(coat_part.base, pink_part.base, same_way: true)
  joint white_joint = fixed(coat_part.base, white_part.base, same_way: true)
}
