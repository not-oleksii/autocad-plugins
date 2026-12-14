# PDFALL offers to move texts off the шари заливки

A лист без заливки is the лист plotted with the шари заливки turned off (ADR 0011). That works only when those layers hold nothing but fills. In one real project the fill layer also held the captions, lengths, pin numbers, notes, tables and even a title block's Аркуш numbers, all of it missing from every лист без заливки and from загальний друк, and nobody noticed until the prints came back. Turning off a layer can't tell a fill from a text, so PDFALL now looks before it plots.

- **What counts.** TEXT, MTEXT, MULTILEADER, LEADER, DIMENSION, ACAD_TABLE, IMAGE and TOLERANCE on a шар заливки in Model space, inside a лист's рамка (by the point that places it: a dimension's text, or else its first point). Lines, polylines and hatches are left alone, since a fill is made of those. Специфікації and текстові документи are not checked: they have no variant без заливки.
- **Asked, with moving as the default.** PDFALL lists how many there are in each лист and asks «Перенести / Друкувати / Скасувати», Enter meaning move. Moving is what nearly everyone wants, and the other two keep the old behaviour or stop.
- **Moved onto «Написи».** `*pdfall-text-layer*`, made when the drawing hasn't got it and turned on if it is off. BPTOOLS already puts its labels there and never treats it as a шар заливки.
- **Nothing looks different.** A colour, linetype or lineweight an object took from its шар заливки becomes its own before it moves, so the filled лист plots as before. The move uses CHPROP, not entmod: entmod disassociates a dimension from what it measures.
- **The drawing changes.** Unlike the date (ADR 0005), this is a fix to the drawing itself and should stay, so PDFALL saves it with the rest before plotting, as it already does.
- **A locked layer is left alone.** Its objects stay where they are, and PDFALL warns how many it couldn't move.

## Consequences

- A drawing that keeps a text on a шар заливки on purpose, to hide it from the листи без заливки, gets the question on every run; «Друкувати» keeps it there.
- Every PDFALL run selects the шари заливки once more; on a large drawing that costs well under a second.
