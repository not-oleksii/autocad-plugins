;;; BPTOOLS: tools for drawing the листи of a джгут, so every label has the same look.
;;;   BPPOS     a позиційний номер on a leader, numbered on across the марка
;;;   BPPIN     номери контактів, one per click
;;;   BPWIRE    колір проводу, from one list
;;;   BPNAME    назва роз'єму
;;;   BPVIEW    the «Вигляд з …» note
;;;   BPFIG     the «Рис. N» caption, numbered on across the марка
;;;   BPBLANK   a whole «Рис. N. Заготовка M» figure (wires, a braided sleeve or heat-shrink), in a cell
;;;             of the лист's 3x3 grid
;;;   BPLEAD    a виноска with a short note (ТТ, ПМЛ, «Не лудити!» …)
;;;   BPREF     a виноска with wire numbers and the рис. of their заготовка under the shelf
;;;   BPSTYLE   gives texts already drawn the style of a kind of label
;;;   BPPART    pastes a вигляд of a part of the library
;;;   BPCENTER  centres texts between the outermost points of other objects
;;;   BPNEW     a new drawing from the BPTOOLS template
;;; The ribbon tab also has TEXTALIGN and MLEADERALIGN, AutoCAD's own alignment commands.
;;;
;;; Terms are defined in GLOSSARY.md, the design in docs/adr. Every command first brings the
;;; стиль оформлення into the drawing and puts back what someone changed in it (docs/adr/0001).
;;; The source is split into src\lsp\*.lsp and the helpers every plugin shares, ..\common\lsp\*.lsp,
;;; which build.bat joins in name order into one bptools.lsp (../docs/adr/0002). Each file's header
;;; lists the functions the other files may call.

(vl-load-com)

(setq *bptools-version* "1.3.0")

;;; ---- Стиль оформлення -------------------------------------------------------
;;; One text style per kind of label, ISOCPEUR italic (ГОСТ 2.304 type B), at a fixed height in mm
;;; on the sheet (рамки are drawn full size). As (kind style-name height keyword): kind is how the
;;; code names it, keyword the word BPSTYLE offers for it. Change a height here, never label by label.
(setq *bptools-styles*
  '(("pos"       "Позиційний номер"     5.0 "Позиційний")
    ("pin"       "Номер контакту"       2.5 "Контакт")
    ("pin-small" "Номер контакту малий" 1.8 "Малий")
    ("wire"      "Колір проводу"        3.5 "Колір")
    ("name"      "Назва роз'єму"        3.5 "Назва")
    ("view"      "Вигляд"               3.5 "Вигляд")
    ("figure"    "Підпис рисунка"       5.0 "Рисунок")
    ("note"      "Примітка"             3.5 "Примітка")
    ("lead"      "Виноска"              3.5 "Виноска")
    ("dim"       "Розміри"              3.5 "Розміри")))

;; The kinds of label written as multiline text (MTEXT): pasted as one row, as wide as their text,
;; but their width can be dragged narrower at any time and they wrap. The others are single-line TEXT.
(setq *bptools-multiline* '("name" "view" "figure" "note"))

;; The font of every style: ISOCPEUR italic, which AutoCAD installs into Windows\Fonts.
(setq *bptools-font* "isocpeui.ttf")

;; The layer every label goes on: never a шар заливки, so no label is lost from the листи без заливки.
(setq *bptools-layer* "Написи")

;; The вигляди a part of the library may have, as (key how-the-block-name-ends), in the order BPPART
;; lists them. A library block is named «<part> — <вигляд>», such as «D-Sub DB-09F — з лицьового
;; боку» (docs/adr/0002). The parts drawn for the листи have the faces of a роз'єм; the parts of the
;; components library have the 10 views of its drawings, named by where they are seen from
;; (spelled the same in tools\components\make_components.py).
(setq *bptools-views*
  '(("front" "з лицьового боку")
    ("back" "з монтажного боку")
    ("contacts" "з боку контактів")
    ("from-front" "спереду")
    ("from-back" "ззаду")
    ("top" "зверху")
    ("bottom" "знизу")
    ("left" "зліва")
    ("right" "справа")
    ("side" "збоку")
    ("iso-left-top" "спереду зліва зверху")
    ("iso-right-top" "спереду справа зверху")
    ("iso-left-bottom" "спереду зліва знизу")
    ("iso-right-bottom" "спереду справа знизу")))
(setq *bptools-part-dash* " — ")

;; The multileader style of позиційні номери (the number on a shelf, a dot on the part, ГОСТ 2.109)
;; and the dimension style, both named after their text style.
(setq *bptools-pos-style* "Позиційний номер")
;; The multileader style of the other виноски: the text in the «Виноска» style on a shelf, an arrow
;; at the object, the first line above the shelf and the rest under it (a рис. reference).
(setq *bptools-lead-style* "Виноска")
(setq *bptools-dim-style* "Розміри")

;; How AutoCAD words Esc in a language other than English, as a wcmatch pattern (Russian:
;; «Функция прервана»).
(setq *bptools-cancel-words* "*рерван*")

;; The folder holding bptools.lsp and BPTOOLS.dwt: the installed BPTOOLS.bundle\Contents.
;; Set it before loading this file to run BPTOOLS from another folder.
(if (not *bptools-home*)
  (setq *bptools-home*
    (cond ((findfile "bptools.lsp") (vl-filename-directory (findfile "bptools.lsp")))
          ((strcat (getenv "APPDATA") "\\Autodesk\\ApplicationPlugins\\BPTOOLS.bundle\\Contents")))))

;;; ---- Заготовки --------------------------------------------------------------
;;; The листи are laid out on a 3x3 grid: a рамка is split into 3 by 3 equal cells from its outer
;;; edge, 140x99 on an A3, and a figure of BPBLANK fills one cell. The drawing is not to scale: the
;;; real length is the dimension's text. The sizes below are in mm on the sheet.
(setq *bptools-grid* 3)

;; How a figure is drawn, in mm on the sheet: the length of a wire or a sleeve as a part of the
;; cell's width, the wires' pitch and thickness, the stripped end's length and thickness, the height
;; of a braided sleeve (cross-hatched, ПЕТ or ПМЛ) and of heat-shrink (a plain rectangle).
(setq *bptools-blank*
  '((length . 0.4) (pitch . 5.0) (wire . 2.75) (end . 6.7) (core . 1.85) (sleeve . 11.0) (shrink . 8.0)))

;; The colour each wire colour of the labels' list is filled with, in the same order: an AutoCAD
;; colour number, or (r g b). nil draws the outline only (white, and any colour typed by name).
(setq *bptools-wire-colours*
  '(7 1 2 3 5 nil (150 75 0) 8 30 (150 60 200) (255 150 200) 4 (154 205 50)))
