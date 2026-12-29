partdown 3
assembly "earphones" {
  use gold_part = part("earphones_gold.part")
  use tip_part = part("earphones_tip.part")
  use white_part = part("earphones_white.part")
  joint tip_joint = fixed(gold_part.base, tip_part.base, same_way: true)
  joint white_joint = fixed(gold_part.base, white_part.base, same_way: true)
}
