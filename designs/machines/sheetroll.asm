partdown 3
assembly "sheetroll" {
  use cream_part = part("sheetroll_cream.part")
  use honey_part = part("sheetroll_honey.part")
  use mustard_part = part("sheetroll_mustard.part")
  joint honey_joint = fixed(cream_part.base, honey_part.base, same_way: true)
  joint mustard_joint = fixed(cream_part.base, mustard_part.base, same_way: true)
}
