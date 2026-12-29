partdown 3
assembly "Traffic lights" {
  use case_part = part("signalbox_case.part")
  use visor_part = part("signalbox_visor.part")
  joint visor_joint = fixed(case_part.base, visor_part.base, same_way: true)
}
