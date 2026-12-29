partdown 3
assembly "scarf" {
  use silk_part = part("scarf_silk.part")
  use trim_part = part("scarf_trim.part")
  joint trim_joint = fixed(silk_part.base, trim_part.base, same_way: true)
}
