# One PDF per марка, named after its десятковий номер

PDFALL left many files for each марка: every лист twice, every специфікація, `загальний` and `загальний друк`. Colleagues hand on one of them, the coloured `загальний`. New drawings also carry a десятковий номер in the title block, which the file should be found by.

- **One PDF by default.** A run leaves `<name>\<name>.pdf`: the coloured листи, then the специфікації and текстові документи. `<name>` is `<марка>_<десятковий номер>`, or the марка alone when the drawing has no number. A марка with a / keeps being written with _.
- **The rest is optional.** Two settings, both off at first, keep the PDF of every аркуш and make `<name> друк.pdf`, the one without fills. With the second off, nothing is plotted twice and PDFALL doesn't ask about шари заливки (ADR 0011, 0013), which matter only to it.
- **Still plotted аркуш by аркуш.** merge.exe reads each title block back before it merges, so PDFALL plots the same single PDFs into the same folder, and merge.exe deletes them (`--tidy`) once the combined PDFs are written with every page. If anything fails, or some аркуш could not be plotted, they stay. merge.exe run by hand never deletes a sheet.
- **What counts as a number.** Three groups or more of letters and digits with dots between, one with three digits or more, and not a date: 123.4.567.890 and АБВГ.123456.789 do, V.1.2 and 22.12.26 don't. The letters after it (СБ) are dropped, since the лист has them and the специфікація doesn't. `pa:decimal` and `is_decimal` have the same rule. It is read from the cell over the name cell or from the name cell, where it is never taken for part of the марка.
- **One марка, one number.** Another number on one of its рамки is an error, as a wrong Аркуш is: splitting the set in two would hide a typo. Plotting anyway takes the first one. A рамка without a number is only a warning.
- **Old PDFs are cleared.** Before plotting, PDFALL deletes its own PDFs in the new folder and in the one named by the марка alone, and merge.exe removes that folder if it is empty (`--old`). A folder with another number stays, with the usual warning: another drawing next to this one may own it.
- **`--only` always.** PDFALL names every folder it plotted, so `--tidy` can't touch the sheets of another drawing that shares `exported files`.

## Consequences

- PDF names changed, so this is a major version (2.0.0).
- `<марка>.pdf` used to mean лист 1 plotted by hand. merge.exe writes `PDFALL` as the creator of what it makes, reads other files of that name as лист 1, and never overwrites one that is a source.
- Correcting a wrong number leaves the folder with the old one, to be deleted by hand.
