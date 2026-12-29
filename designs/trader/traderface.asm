partdown 3
assembly "traderface" {
  use cheek_part = part("traderface_cheek.part")
  use nose_part = part("traderface_nose.part")
  use shade_part = part("traderface_shade.part")
  use skin_part = part("traderface_skin.part")
  use smile_part = part("traderface_smile.part")
  joint nose_joint = fixed(cheek_part.base, nose_part.base, same_way: true)
  joint shade_joint = fixed(cheek_part.base, shade_part.base, same_way: true)
  joint skin_joint = fixed(cheek_part.base, skin_part.base, same_way: true)
  joint smile_joint = fixed(cheek_part.base, smile_part.base, same_way: true)
}
