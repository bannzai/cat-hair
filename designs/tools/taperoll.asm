partdown 3
assembly "taperoll" {
  use paper_part = part("taperoll_paper.part")
  use tape_part = part("taperoll_tape.part")
  joint tape_joint = fixed(paper_part.base, tape_part.base, same_way: true)
}
