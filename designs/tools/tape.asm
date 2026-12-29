partdown 3
assembly "tape" {
  use paper_part = part("tape_paper.part")
  use tape_part = part("tape_tape.part")
  joint tape_joint = fixed(paper_part.base, tape_part.base, same_way: true)
}
