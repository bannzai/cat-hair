partdown 3
assembly "Clock" {
  use brass_part = part("clock_brass.part")
  use case_part = part("clock_case.part")
  use dial_part = part("clock_dial.part")
  use ink_part = part("clock_ink.part")
  use nose_part = part("clock_nose.part")
  use panel_part = part("clock_panel.part")
  joint case_joint = fixed(brass_part.base, case_part.base, same_way: true)
  joint dial_joint = fixed(brass_part.base, dial_part.base, same_way: true)
  joint ink_joint = fixed(brass_part.base, ink_part.base, same_way: true)
  joint nose_joint = fixed(brass_part.base, nose_part.base, same_way: true)
  joint panel_joint = fixed(brass_part.base, panel_part.base, same_way: true)
}
