partdown 3
assembly "pocketwatch" {
  use dial_part = part("pocketwatch_dial.part")
  use gold_part = part("pocketwatch_gold.part")
  use ink_part = part("pocketwatch_ink.part")
  joint gold_joint = fixed(dial_part.base, gold_part.base, same_way: true)
  joint ink_joint = fixed(dial_part.base, ink_part.base, same_way: true)
}
