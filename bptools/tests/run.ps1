# End-to-end test of the built BPTOOLS.bundle without opening AutoCAD:
#   1. in an empty metric drawing: the стиль оформлення is made, left alone when it is right, and
#      put back when changed; then every label command and the заготовки, driven as a user would type at the command
#      line (the console AutoCAD has no dialogs, so BPWIRE and BPPART ask at the command line),
#      the library's parts, and BPCENTER;
#   2. on the PDFALL sample drawing (..\pdfall\examples\*.dxf), if it is there: позиційні номери and
#      Рис. numbers are counted across the марка with PDFALL loaded, across the drawing without,
#      and a рамка's 3x3 grid;
#   3. the template BPTOOLS.dwt;
#   4. the ribbon tab.
# Usage: powershell -ExecutionPolicy Bypass -File tests\run.ps1   (run build.bat first, and
# ..\pdfall\build.bat for part 2)
param(
    [string]$Contents = (Join-Path $PSScriptRoot '..\dist\BPTOOLS.bundle\Contents'),
    [string]$Pdfall = (Join-Path $PSScriptRoot '..\..\pdfall\dist\PDFALL.bundle\Contents'),
    [string]$Work = (Join-Path $env:TEMP 'bptools-test'),
    [string]$Acad = 'C:\Program Files\Autodesk\AutoCAD 2024\accoreconsole.exe',
    [int]$Seconds = 300
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\..\common\tests\acad.ps1')
$Contents = (Resolve-Path $Contents).Path
$failures = @()
if (Test-Path $Work) { Remove-Item $Work -Recurse -Force }
New-Item $Work -ItemType Directory | Out-Null
$iso = 'C:\Program Files\Autodesk\AutoCAD 2024\UserDataCache\en-us\Template\acadiso.dwt'
$c = $Contents -replace '\\', '/'

# LISP the scripts share: the BPTOOLS just built, its settings reset (the console's profile is
# seeded with the real user's), and lines that print what a test looks at.
$load = @"
(setvar "SECURELOAD" 0)
(setq *bptools-home* "$($Contents -replace '\\', '\\')")
(load "$c/bptools.lsp")
(foreach s *bp-setting-defaults* (bp:set-setting (car s) (cdr s)))
(defun show (tag x) (princ (strcat "\n" tag "=")) (prin1 x) (princ "|") (princ))
(defun style-of (name / e) (setq e (entget (tblobjname "STYLE" name))) (list (cdr (assoc 40 e)) (strcase (cdr (assoc 3 e)))))
;; TEXT as (text style layer 72 73), MTEXT as (text style layer "M" attachment rows), rows from its height
(defun texts (/ out) (foreach e (bp:model '((0 . "TEXT,MTEXT")))
  (setq out (cons (if (= (cdr (assoc 0 e)) "TEXT")
                    (list (cdr (assoc 1 e)) (cdr (assoc 7 e)) (cdr (assoc 8 e)) (cdr (assoc 72 e)) (cdr (assoc 73 e)))
                    (list (cdr (assoc 1 e)) (cdr (assoc 7 e)) (cdr (assoc 8 e)) "M" (cdr (assoc 71 e)) (fix (+ 0.5 (/ (cdr (assoc 43 e)) (* 1.6 (cdr (assoc 40 e))))))))
                  out))) (reverse out))
(defun attribs (ins / e out) (setq e (entnext ins))
  (while (and e (= (cdr (assoc 0 (entget e))) "ATTRIB")) (setq out (cons (entget e) out) e (entnext e))) (reverse out))
(defun pin-x (ins tag) (vl-some '(lambda (a) (if (= (cdr (assoc 2 a)) tag) (car (cdr (assoc 11 a))))) (attribs ins)))
(defun mid-of (e / b) (setq b (bp:box e)) (list (/ (+ (caar b) (caadr b)) 2.0) (/ (+ (cadar b) (cadadr b)) 2.0)))
(defun mleaders (/ out) (foreach e (bp:model '((0 . "MULTILEADER"))) (setq out (cons (list (cdr (assoc 304 e)) (cdr (assoc 8 e))) out))) (reverse out))
"@

Write-Host 'The стиль оформлення and the label commands in an empty drawing...'
$scr = @"
$load
(show "MADE" (bp:ensure-styles))
(show "AGAIN" (bp:ensure-styles))
(show "STYLES" (mapcar '(lambda (s) (cons (cadr s) (style-of (cadr s)))) *bptools-styles*))
(setq ds (entget (tblobjname "DIMSTYLE" *bptools-dim-style*)))
(show "DIM" (list (cdr (assoc 140 ds)) (cdr (assoc 2 (entget (cdr (assoc 340 ds)))))))
(setq ms (dictsearch (cdr (assoc -1 (dictsearch (namedobjdict) "ACAD_MLEADERSTYLE"))) *bptools-pos-style*))
(show "MLSTYLE" (list (cdr (assoc 45 ms)) (cdr (assoc 2 (entget (cdr (assoc 342 ms))))) (cdr (assoc 2 (entget (cdr (assoc 341 ms))))) (cdr (assoc 174 ms))))
(setq e (entget (tblobjname "STYLE" (bp:kind-style "pin"))))
(entmod (subst '(40 . 3.11) (assoc 40 e) (subst '(3 . "arial.ttf") (assoc 3 e) e)))
(setq e (entget (tblobjname "LAYER" *bptools-layer*)))
(entmod (subst '(62 . -7) (assoc 62 e) (subst '(70 . 4) (assoc 70 e) e)))
(show "RESTORED" (bp:ensure-styles))
(show "PIN-STYLE" (style-of (bp:kind-style "pin")))
(setq e (entget (tblobjname "LAYER" *bptools-layer*)))
(show "LAYER" (list (cdr (assoc 62 e)) (cdr (assoc 70 e))))
(bp:add-pos "7" '(0.0 0.0) '(20.0 10.0))
(show "ADD-POS" (mleaders))
BPPOS
0,40

20,50
30,40
3
50,50

(show "BPPOS" (mleaders))
BPPIN
100,100
110,100
Номер
5
120,100
Малий
130,100

BPWIRE
3
50,0
60,0

BPNAME
JST GH 1.25 4 pin
70,0
BPNAME

80,0
BPVIEW
Монтажний
90,0
BPFIG
0,-50

Схема з'єднань
BPFIG
0,-60
5

(entmake '((0 . "TEXT") (10 0.0 -80.0 0.0) (40 . 3.11) (1 . "Ручний напис") (7 . "Standard") (8 . "0")))
BPSTYLE
_L

Колір
(show "TEXTS" (texts))
(show "PARTS" (vl-every '(lambda (n) (member n (bp:part-names))) '("D-Sub DB-09F" "D-Sub DB-09M" "D-Sub DB-15F" "D-Sub DB-15M" "Futaba - F" "Futaba - M" "JST GH 1.25 3 pin" "JST GH 1.25 4 pin")))
(show "VIEWS" (mapcar 'cadr (bp:part-views "D-Sub DB-09F")))
(setvar "CLAYER" "0")
(bp:set-setting "Part" "D-Sub DB-15F")
BPPART

1
90
2
200,200
(setq d (car (bp:model (list '(0 . "INSERT") (cons 2 "D-Sub DB-15F — з лицьового боку")))) ins (cdr (assoc -1 d)))
(show "PASTED" (list (cdr (assoc 2 d)) (cdr (assoc 8 d)) (fix (+ 0.5 (* 180 (/ (cdr (assoc 50 d)) pi)))) (cdr (assoc 41 d)) (length (attribs ins))))
(setq seen nil)
(foreach a (attribs ins) (if (not (member (setq x (list (cdr (assoc 50 a)) (cdr (assoc 40 a)) (cdr (assoc 7 a)))) seen)) (setq seen (cons x seen))))
(show "UPRIGHT" seen)
(show "NAME-NEXT" (bp:setting "Name"))
(setq ip (cdr (assoc 10 d)))
(show "LABELS" (mapcar '(lambda (s / e) (setq e (vl-some '(lambda (e) (if (= (cdr (assoc 1 e)) s) e)) (bp:model '((0 . "MTEXT")))))
                          (if e (list s (cdr (assoc 7 e)) (< (cadr (cdr (assoc 10 e))) (cadr ip)))))
                       '("D-Sub DB-15F" "Вигляд з лицьового боку")))
(setq some '("D-Sub DB-09F" "Futaba - F" "Futaba - M" "JST GH 1.25 3 pin" "JST GH 1.25 4 pin"))
(show "SEARCH" (list (bp:part-search "gh" some) (bp:part-search " FUTABA " some) (bp:part-search "xyz" (bp:part-names))))
(defun pin-y (ins tag) (vl-some '(lambda (a) (if (= (cdr (assoc 2 a)) tag) (cadr (cdr (assoc 11 a))))) (attribs ins)))
(setq fu (bp:paste-part (car (bp:part-views "Futaba - F")) '(600.0 300.0 0.0) 0 1))
(show "FUTABA" (list (mapcar 'cadr (bp:part-views "Futaba - F")) (> (pin-y fu "PIN1") (pin-y fu "PIN3")) (> (pin-x fu "PIN1") 600.0)
                     (mapcar 'cadr (bp:part-views "D-Sub DB-15F")) (length (attribs (bp:paste-part (car (bp:part-views "JST GH 1.25 4 pin")) '(700.0 300.0 0.0) 0 1))) (mapcar 'cadr (bp:part-views "JST GH 1.25 4 pin"))))
(setq gh (car (bp:part-views "JST GH 1.25 4 pin")) gb (bp:turned-box gh 90 1.0))
(show "BOX-HOLDS-NUMBERS" (vl-every '(lambda (n / x y) (setq x (- (cadr n)) y (car n)) (and (< (caar gb) x (caadr gb)) (< (cadar gb) y (cadadr gb)))) (nth 5 gh)))
(setq f (bp:paste-part (car (bp:part-views "D-Sub DB-09F")) '(300.0 300.0 0.0) 0 1)
      b (bp:paste-part (cadr (bp:part-views "D-Sub DB-09F")) '(400.0 300.0 0.0) 0 1)
      m (bp:paste-part (car (bp:part-views "D-Sub DB-09M")) '(500.0 300.0 0.0) 0 1))
(show "PIN1" (list (> (pin-x f "PIN1") (pin-x f "PIN5")) (< (pin-x b "PIN1") (pin-x b "PIN5")) (< (pin-x m "PIN1") (pin-x m "PIN5"))))
(bp:set-setting "Pins" "0")
(setq np (bp:paste-part (car (bp:part-views "D-Sub DB-09F")) '(300.0 200.0 0.0) 0 1))
(show "NO-PINS" (list (length (attribs np)) (bp:pins (car (bp:part-views "D-Sub DB-09F"))) (length (attribs f))))
(bp:set-setting "Pins" "1")
(defun blocks (/ b out) (while (setq b (tblnext "BLOCK" (null b))) (setq out (cons (cdr (assoc 2 b)) out))) out)
(defun block-size (name / e n) (setq e (cdr (assoc -2 (tblsearch "BLOCK" name))) n 0) (while e (setq n (1+ n) e (entnext e))) n)
(setq xt (bp:part-views "XT60_M") out (bp:outline (car xt)))
(show "XT60-VIEWS" (mapcar 'cadr xt))
(setq bx (nth 3 (car xt)) half (* 0.51 (max (- (caddr bx) (car bx)) (- (cadddr bx) (cadr bx)))))
(show "OUTLINE" (list (> (length out) 100) (= 0 (rem (length out) 4)) (vl-every '(lambda (x) (<= (abs x) half)) out)))
(setq xi (bp:paste-part (car xt) '(800.0 300.0 0.0) 0 1))
(show "XT60-PASTED" (list (cdr (assoc 2 (entget xi))) (> (block-size "XT60_M — спереду") 10)
                          (vl-remove-if-not '(lambda (n) (or (= (vl-string-search "XT60_M — " n) 0) (= n "BPTOOLS-part-file"))) (blocks))))
(bp:paste-part (nth 5 xt) '(850.0 300.0 0.0) 0 1)
(show "XT60-SECOND" (acad_strlsort (vl-remove-if-not '(lambda (n) (= (vl-string-search "XT60_M — " n) 0)) (blocks))))
(setq lg (car (bp:part-views "Leergehäuse, Kabel-Platine RM 2,54 mm - 1 x 10")))
(show "SAFE-BLOCK" (cdr (assoc 2 (entget (bp:paste-part lg '(900.0 300.0 0.0) 0 1)))))
(show "COMPONENTS" (length (vl-remove-if-not '(lambda (p) (= (type (nth 4 p)) 'STR)) *bptools-parts*)))
(bp:set-part-label "XT60_M" "  XT60 роз'єм живлення ")
(show "RENAMED" (list (bp:part-label "XT60_M") (bp:part-search "ЖИВЛЕННЯ" (bp:part-names)) (car (bp:by-label (list "XT60_F" "XT60_M")))))
(setq xr (bp:paste-part (car xt) '(800.0 400.0 0.0) 0 1))
(show "RENAMED-PASTED" (list (bp:setting "Name") (if (vl-some '(lambda (e) (= (cdr (assoc 1 e)) "XT60 роз'єм живлення")) (bp:model '((0 . "MTEXT")))) T)
                             (cdr (assoc 2 (entget xr)))))
(bp:set-part-label "XT60_M" "XT60_M")
(show "UNNAMED" (bp:part-label "XT60_M"))
(setq ph (vl-some '(lambda (e) (if (= (cadr e) "bottom") e)) (bp:part-views "PHR-4")) phi (bp:paste-part ph '(950.0 300.0 0.0) 0 1))
(defun distinct (l / out) (foreach x l (if (not (member x out)) (setq out (cons x out)))) out)
(defun view-of (part key) (vl-some '(lambda (e) (if (= (cadr e) key) e)) (bp:part-views part)))
(show "PHR-PINS" (list (length (attribs phi)) (> (pin-x phi "PIN1") (pin-x phi "PIN4")) (length (nth 5 (view-of "PHR-4" "from-front"))) (nth 5 (view-of "PHR-4" "left"))
  (length (distinct (mapcar 'cadr (nth 5 (view-of "SH1.0 90 Socket - BM20B-SRSS-TB" "from-front")))))))
(entmake '((0 . "LINE") (10 0.0 -200.0 0.0) (11 100.0 -200.0 0.0)))
(entmake '((0 . "LINE") (10 0.0 -240.0 0.0) (11 100.0 -240.0 0.0)))
(entmake '((0 . "TEXT") (10 10.0 -230.0 0.0) (40 . 2.5) (1 . "ABC") (7 . "Standard") (8 . "0")))
BPCENTER
_L

_W
-1,-250
101,-195


(show "CENTER-H" (list (equal (car (mid-of (entlast))) 50.0 0.01) (mid-of (entlast))))
(bp:add-text "name" "Futaba - M" '(20.0 -236.0 0.0))
BPCENTER
_L

_W
-1,-250
101,-195

Вертикально
(show "CENTER-V" (list (equal (cadr (mid-of (entlast))) -220.0 0.01) (mid-of (entlast))))
(setq ms (dictsearch (cdr (assoc -1 (dictsearch (namedobjdict) "ACAD_MLEADERSTYLE"))) *bptools-lead-style*))
(show "LEADSTYLE" (list (cdr (assoc 45 ms)) (cdr (assoc 2 (entget (cdr (assoc 342 ms))))) (cdr (assoc 174 ms))))
(setvar "OSMODE" 0)
(setq before (entlast))
BPBLANK

1,9
660
4,5
3
п.1
0,-400


BPBLANK
Обплетення
335
200,-400


BPREF
0,-500
1,2
6
20,-510

BPLEAD
0,-550
1
20,-560

(setq made nil e before)
(while (setq e (entnext e)) (setq made (cons (entget e) made)))
(defun count-of (type layer) (length (vl-remove-if-not '(lambda (d) (and (= (cdr (assoc 0 d)) type) (= (cdr (assoc 8 d)) layer))) made)))
(show "BLANK-TEXTS" (mapcar '(lambda (d) (list (cdr (assoc 1 d)) (cdr (assoc 7 d)))) (vl-remove-if-not '(lambda (d) (member (cdr (assoc 0 d)) '("TEXT" "MTEXT"))) (reverse made))))
(show "BLANK-PARTS" (list (count-of "HATCH" "0") (count-of "LWPOLYLINE" "0") (count-of "ELLIPSE" "0")
                          (mapcar '(lambda (d) (cdr (assoc 1 d))) (vl-remove-if-not '(lambda (d) (= (cdr (assoc 0 d)) "DIMENSION")) (reverse made)))))
(show "BLANK-LEADERS" (mapcar '(lambda (d) (cdr (assoc 304 d))) (vl-remove-if-not '(lambda (d) (= (cdr (assoc 0 d)) "MULTILEADER")) (reverse made))))
(princ "\nEND-OF-TEST")
QUIT
Y
"@
$log = Invoke-Acad $Work 'labels' $scr $iso
function Value($tag) { if ($log -match "(?m)^$tag=(.*?)\|") { $Matches[1] } else { '<none>' } }
# Whether the printed list holds every one of these items, in any order.
function Holds($list, $items) { @($items | Where-Object { -not $list.Contains($_) }).Count -eq 0 }
Check ($log -match 'END-OF-TEST') 'the script ran to the end'
Check ((Value 'MADE') -match 'Позиційний номер' -and (Value 'MADE') -match 'Написи' -and (Value 'MADE') -match '"Розміри"') "the first run makes every style and the layer ($(Value 'MADE'))"
Check ((Value 'AGAIN') -eq 'nil') 'a second run finds nothing to make or put back'
$styles = Value 'STYLES'
Check ($styles -match [regex]::Escape('("Позиційний номер" 5.0 "ISOCPEUI.TTF")') -and $styles -match [regex]::Escape('("Номер контакту" 2.5 "ISOCPEUI.TTF")') -and
       $styles -match [regex]::Escape('("Номер контакту малий" 1.8 "ISOCPEUI.TTF")') -and $styles -match [regex]::Escape('("Підпис рисунка" 5.0 "ISOCPEUI.TTF")')) `
    "each kind of label has its text style in ISOCPEUR italic at its height ($styles)"
Check ((Value 'DIM') -eq '(3.5 "Розміри")') "the «Розміри» dimension style writes its numbers 3.5 high in the «Розміри» style ($(Value 'DIM'))"
Check ((Value 'MLSTYLE') -eq '(5.0 "Позиційний номер" "_Dot" 5)') "позиційні номери: 5 high in their style, a dot at the part, the number on the shelf ($(Value 'MLSTYLE'))"
Check ((Value 'RESTORED') -eq '("Номер контакту" "Написи")' -and (Value 'PIN-STYLE') -eq '(2.5 "ISOCPEUI.TTF")' -and (Value 'LAYER') -eq '(7 0)') `
    "a style changed by hand is put back, and the layer turned on and unlocked ($(Value 'RESTORED'), $(Value 'PIN-STYLE'), $(Value 'LAYER'))"
Check ((Value 'ADD-POS') -eq '(("7" "Написи"))') "a позиційний номер is a multileader with the number, on «Написи» ($(Value 'ADD-POS'))"
$pos = Value 'BPPOS'
Check ((Holds $pos '("7" "Написи")', '("8" "Написи")', '("3" "Написи")') -and ([regex]::Matches($pos, '"Написи"').Count -eq 3)) "BPPOS offers the next number (8) and takes another typed (3) ($pos)"
$texts = Value 'TEXTS'
Check (Holds $texts '("1" "Номер контакту" "Написи" 1 2)', '("2" "Номер контакту" "Написи" 1 2)', '("5" "Номер контакту" "Написи" 1 2)', '("6" "Номер контакту малий" "Написи" 1 2)') `
    'BPPIN numbers the pins one per click, centred, goes on from the number given, and switches to the small style'
Check ([regex]::Matches($texts, [regex]::Escape('("Жовтий" "Колір проводу" "Написи" 1 2)')).Count -eq 2) 'BPWIRE puts colour 3 of the list wherever it is clicked'
Check ([regex]::Matches($texts, [regex]::Escape('("JST GH 1.25 4 pin" "Назва роз''єму" "Написи" "M" 5 1)')).Count -eq 2) 'BPNAME writes the name typed as one row of multiline text, centred, and offers it again the next time'
Check (Holds $texts '("Вигляд з монтажного боку" "Вигляд" "Написи" "M" 5 1)') 'BPVIEW writes the note of the side picked'
Check (Holds $texts '("Рис. 1. Схема з''єднань" "Підпис рисунка" "Написи" "M" 5 1)', '("Рис. 5." "Підпис рисунка" "Написи" "M" 5 1)') 'BPFIG numbers the captions and takes a number typed'
Check (Holds $texts '("Ручний напис" "Колір проводу" "Написи" 0 0)') "BPSTYLE gives a text typed by hand the style picked ($texts)"
Check ($log -match 'Стиль «Колір проводу» отримали написів: 1') 'and says how many'
Check ($log -notmatch 'Помилка BP') 'no command stopped with an error'
Check ((Value 'PARTS') -eq 'T' -and (Value 'VIEWS') -eq '("front" "back")') `
    'the library has the generated D-Sub, Futaba and JST GH parts'
Check ([int](Value 'COMPONENTS') -gt 2000) "and every view of the components library's drawings ($(Value 'COMPONENTS'))"
Check ((Value 'XT60-VIEWS') -eq '("from-front" "from-back" "top" "bottom" "left" "right" "iso-left-top" "iso-right-top" "iso-left-bottom" "iso-right-bottom")') "a part of the components library has its drawing's 10 views ($(Value 'XT60-VIEWS'))"
Check ((Value 'OUTLINE') -eq '(T T T)') "its preview's lines are read from its file, within its extents ($(Value 'OUTLINE'))"
Check ((Value 'XT60-PASTED') -eq '("XT60_M — спереду" T ("XT60_M — спереду"))') "BPPART pastes one view of it and leaves none of the others or the drawing they came in ($(Value 'XT60-PASTED'))"
Check ((Value 'XT60-SECOND') -eq '("XT60_M — спереду" "XT60_M — справа")') "pasting another view brings in just that one ($(Value 'XT60-SECOND'))"
Check ((Value 'SAFE-BLOCK') -eq '"Leergehäuse. Kabel-Platine RM 2.54 mm - 1 x 10 — спереду"') "a part whose name has a comma is pasted, its block named with a point ($(Value 'SAFE-BLOCK'))"
Check ((Value 'RENAMED') -eq '("XT60 роз''єм живлення" ("XT60_M") "XT60_M")') "a part renamed on this PC keeps the name, is found by it and sorted by it ($(Value 'RENAMED'))"
Check ((Value 'RENAMED-PASTED') -eq '("XT60 роз''єм живлення" T "XT60_M — спереду")') "and is pasted with it as its name, its block keeping the library's ($(Value 'RENAMED-PASTED'))"
Check ((Value 'UNNAMED') -eq '"XT60_M"') 'giving it back the library''s name takes the rename back'
Check ((Value 'PHR-PINS') -eq '(4 T 4 nil 3)') "a part of the components library pastes with its pin numbers, pin 1 at the right of a JST PHR from below, numbered from the side too but not along its row, and a 1.0 pitch's numbers in a zig-zag of 3 steps ($(Value 'PHR-PINS'))"
Check ((Value 'LABELS') -eq '(("D-Sub DB-15F" "Назва роз''єму" T) ("Вигляд з лицьового боку" "Вигляд" T))') "the part's name and its «Вигляд з …» note are placed under it ($(Value 'LABELS'))"
Check ((Value 'SEARCH') -eq '(("JST GH 1.25 3 pin" "JST GH 1.25 4 pin") ("Futaba - F" "Futaba - M") nil)') "the window's search finds parts by any part of their name, ignoring case ($(Value 'SEARCH'))"
Check ((Value 'FUTABA') -eq '(("front" "back" "side") T T ("front" "back" "top" "side") 4 ("front" "back" "side"))') "Futaba has front, back and side, pin 1 at the top and numbers on the right; DB-15F has top and side views too; JST GH 4 pin has 4 numbers and a side view ($(Value 'FUTABA'))"
Check ((Value 'BOX-HOLDS-NUMBERS') -eq 'T') 'the extents BPPART fits its preview and the labels to include the pin numbers, turned too'
Check ((Value 'PASTED') -eq '("D-Sub DB-15F — з лицьового боку" "0" 90 2.0 15)') "BPPART pastes the вигляд picked, turned and scaled as asked, on the current layer, with its 15 pin numbers ($(Value 'PASTED'))"
Check ((Value 'UPRIGHT') -eq '((0.0 1.8 "Номер контакту малий"))') "the pin numbers stay upright and 1.8 high whatever the rotation and scale ($(Value 'UPRIGHT'))"
Check ((Value 'NAME-NEXT') -eq '"D-Sub DB-15F"') 'BPNAME then offers the name of the part pasted'
Check ((Value 'PIN1') -eq '(T T T)') 'pin 1 is at the right of a female роз''єм seen from the front, at the left seen from the back, and at the left of a male one from the front'
Check ((Value 'NO-PINS') -eq '(0 nil 9)') "without «З номерами контактів» the part goes in without its pin numbers, while one pasted with them keeps all 9 ($(Value 'NO-PINS'))"
Check ((Value 'CENTER-H') -match '^\(T ') "BPCENTER moves a text across to midway between the objects' outermost points ($(Value 'CENTER-H'))"
Check ((Value 'CENTER-V') -match '^\(T ') "and, Вертикально, up or down ($(Value 'CENTER-V'))"
Check ((Value 'LEADSTYLE') -eq '(3.5 "Виноска" 6)') "the «Виноска» multileader style writes 3.5 high, the first line on the shelf ($(Value 'LEADSTYLE'))"
Check ((Value 'BLANK-TEXTS') -eq '(("Рис. 6. Заготовка 1" "Підпис рисунка") ("Чорний" "Колір проводу") ("Помаранчевий" "Колір проводу") ("Рис. 7. Заготовка 2" "Підпис рисунка"))') `
    "BPBLANK captions its figures with the next Рис. and Заготовка numbers and names the wires' colours ($(Value 'BLANK-TEXTS'))"
Check ((Value 'BLANK-PARTS') -eq '(7 7 1 ("660" "3" "3" "335"))') "it draws the wires as filled bars with hatched stripped ends, an ellipse round them, the sleeve cross-hatched, and the lengths as dimension texts ($(Value 'BLANK-PARTS'))"
Check ((Value 'BLANK-LEADERS') -eq '("4,5" "п.1" "У розтягнутому стані" "1,2\\Pрис.6" "ТТ")') "the виноски: wire numbers, the ends' note, the sleeve's, BPREF's numbers over «рис.6», BPLEAD's ТТ ($(Value 'BLANK-LEADERS'))"
Check ($log -match 'Тут немає рамки з маркою') 'outside a рамка the figure is centred on the point, and BPBLANK says so'

$dxf = Get-ChildItem (Join-Path $PSScriptRoot '..\..\pdfall\examples') -Filter '*.dxf' -ErrorAction SilentlyContinue | Select-Object -First 1
if ($dxf -and (Test-Path (Join-Path $Pdfall 'pdfall.lsp'))) {
    Write-Host 'Numbers across the марка, on the PDFALL sample drawing...'
    $p = $Pdfall -replace '\\', '/'
    $scr = @"
(setq *pdfall-home* "$($Pdfall -replace '\\', '\\')")
(load "$p/pdfall.lsp")
$load
(defun mid (m / r) (setq r (vl-some '(lambda (r) (if (= (pa:get 'marka r) m) r)) (car (pa:read-drawing))))
  (mapcar '(lambda (a b) (/ (+ a b) 2.0)) (pa:get 'll r) (pa:get 'ur r)))
(setq k1 (mid "К1") p1 (mid "1П"))
(bp:ensure-styles)
(bp:add-pos "50" k1 (mapcar '+ k1 '(10.0 10.0 0.0)))
(bp:add-pos "90" p1 (mapcar '+ p1 '(10.0 10.0 0.0)))
(bp:add-text "figure" (bp:figure-text 2 "") k1)
(show "WITH-PDFALL" (list (bp:next-pos k1) (bp:next-pos p1) (bp:next-figure k1) (bp:next-figure p1)))
(setq pdfall:marka-at nil)
(setq cell (bp:grid-cell k1))
(show "GRID" (list (equal (list (car cell) (cadr cell)) (list (car k1) (cadr k1)) 0.01) (equal (* 3 (caddr cell)) (- (caddr (pdfall:frame-at k1)) (car (pdfall:frame-at k1))) 0.01)))
(show "WITHOUT-PDFALL" (list (bp:next-pos k1) (bp:next-figure p1)))
(princ "\nEND-OF-TEST")
QUIT
Y
"@
    $nlog = Invoke-Acad $Work 'numbers' $scr $dxf.FullName
    $log = $nlog
    Check ((Value 'WITH-PDFALL') -eq '(51 91 3 1)') "with PDFALL, the next number counts only the марка's own (К1: 51, 1П: 91, Рис. in К1: 3, in 1П: 1) ($(Value 'WITH-PDFALL'))"
    Check ((Value 'GRID') -eq '(T T)') "a point in the middle of a рамка is in the middle cell of its 3x3 grid, a third of its width ($(Value 'GRID'))"
    Check ((Value 'WITHOUT-PDFALL') -eq '(91 3)' -and $nlog -match 'PDFALL не завантажено') "without PDFALL, across the whole drawing, and it says so ($(Value 'WITHOUT-PDFALL'))"
}
else { Write-Host '  (skipped: no ..\pdfall\examples\*.dxf or no built PDFALL)' }

Write-Host 'The template...'
$scr = @"
(princ (strcat "\nCURRENT=" (getvar "CLAYER") "," (getvar "TEXTSTYLE") "," (getvar "CMLEADERSTYLE") "," (getvar "DIMSTYLE") "," (itoa (getvar "INSUNITS")) "|"))
(princ (strcat "\nHAS=" (if (and (tblobjname "LAYER" "Написи") (tblobjname "STYLE" "Номер контакту")) "yes" "no") "|"))
QUIT
Y
"@
$log = Invoke-Acad $Work 'template' $scr (Join-Path $Contents 'BPTOOLS.dwt')
Check ((Value 'CURRENT') -eq '0,Примітка,Позиційний номер,Розміри,4' -and (Value 'HAS') -eq 'yes') "BPTOOLS.dwt has the styles, with «Примітка», «Позиційний номер» and «Розміри» current, in mm ($(Value 'CURRENT'))"

Write-Host 'The ribbon tab...'
[Reflection.Assembly]::LoadFrom('C:\Program Files\Autodesk\AutoCAD 2024\AcCui.dll') | Out-Null
$cs = New-Object Autodesk.AutoCAD.Customization.CustomizationSection((Join-Path $Contents 'BPTOOLS.cuix'))
$tab = $cs.MenuGroup.RibbonRoot.RibbonTabSources | Select-Object -First 1
$macros = @($cs.MenuGroup.MacroGroups | ForEach-Object { $_.MenuMacros } | ForEach-Object { $_.macro.CLICommand })
Check ($tab.Text -eq 'Креслення') "BPTOOLS.cuix has a «Креслення» tab ($($tab.Text))"
Check ((@('BPPOS', 'BPPIN', 'BPWIRE', 'BPNAME', 'BPVIEW', 'BPFIG', 'BPBLANK', 'BPREF', 'BPLEAD', 'BPSTYLE', 'TEXTALIGN', 'MLEADERALIGN', 'BPNEW') | Where-Object { $macros -notcontains $_ }).Count -eq 0) `
    "with a button for each command ($($macros -join ', '))"
Check (@(Get-ChildItem $Contents -Filter '*_32.png').Count -eq 15) 'and an icon for each'

if ($failures) { Write-Host "FAILED: $($failures -join '; ')"; exit 1 } else { Write-Host 'All passed.' }
