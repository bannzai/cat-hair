partdown 3
assembly "Cat shelf" {
  use button_part = part("catshelf_button.part")
  use coral_part = part("catshelf_coral.part")
  use eyes_part = part("catshelf_eyes.part")
  use fish_part = part("catshelf_fish.part")
  use ink_part = part("catshelf_ink.part")
  use rope_part = part("catshelf_rope.part")
  use teal_part = part("catshelf_teal.part")
  use wood_part = part("catshelf_wood.part")
  joint coral_joint = fixed(button_part.base, coral_part.base, same_way: true)
  joint eyes_joint = fixed(button_part.base, eyes_part.base, same_way: true)
  joint fish_joint = fixed(button_part.base, fish_part.base, same_way: true)
  joint ink_joint = fixed(button_part.base, ink_part.base, same_way: true)
  joint rope_joint = fixed(button_part.base, rope_part.base, same_way: true)
  joint teal_joint = fixed(button_part.base, teal_part.base, same_way: true)
  joint wood_joint = fixed(button_part.base, wood_part.base, same_way: true)
}
