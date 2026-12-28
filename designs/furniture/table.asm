partdown 3
assembly "Table" {
  use top_part = part("table_top.part")
  use apron_part = part("table_apron.part")
  use legs_part = part("table_legs.part")
  use drawer_part = part("table_drawer.part")
  use brass_part = part("table_brass.part")
  joint apron_joint = fixed(top_part.base, apron_part.base, same_way: true)
  joint legs_joint = fixed(top_part.base, legs_part.base, same_way: true)
  joint drawer_joint = fixed(top_part.base, drawer_part.base, same_way: true)
  joint brass_joint = fixed(top_part.base, brass_part.base, same_way: true)
}
