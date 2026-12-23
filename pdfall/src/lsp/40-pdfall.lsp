;;; ---- PDFALL -----------------------------------------------------------------
;;; With two марки or more, asks which to plot (docs/adr/0012).
;;; Checks every марка, plots every рамка to PDF with the day's date in its Дата cell and runs
;;; merge.exe. When the check finds problems, the user may plot anyway: the рамки are then numbered
;;; in the file names as PDFNUM would number them, and a рамка without a марка is named after its
;;; organisation cell, or Без_марки.
;;; The PDF of a марка and its folder are named after the марка and its десятковий номер
;;; (docs/adr/0014).
;;; Defines c:PDFALL; nothing here is called from the other files.
;;; Paper sizes, A4 листи and old drawings: docs/adr/0008-read-old-drawings.md; every A size and
;;; текстові документи: docs/adr/0009-every-a-size-and-settings-for-pasting.md.

;;; ---- Checks -----------------------------------------------------------------

(defun pa:check (marka kind items / n nums out r k)
  ;; Settles and checks the sheet numbers of one kind of one марка. Returns the items, numbered.
  (setq n (length items))
  (if (= n 1)
    (progn
      (setq r (car items))
      (if (or (null (pa:get 'sheet r)) (null (pa:get 'total r)))
        (pa:warn (pa:msg "check.single-empty" (list "marka" marka "kind" (pa:kind-name kind)))))
      (if (null (pa:get 'sheet r)) (setq items (list (pa:put 'sheet 1 r))))))
  (foreach r items
    (if (null (pa:get 'sheet r))
      (pa:err (if (pa:sheet-cell-p r)
                (pa:msg "check.sheet-empty" (list "marka" marka "kinds" (pa:kind-pl kind) "n" n))
                (pa:msg "check.no-label" (list "marka" marka "label" (pa:label "sheet"))))
              r)))
  (setq nums (vl-remove nil (mapcar '(lambda (r) (pa:get 'sheet r)) items)))
  (foreach r items
    (setq k (pa:get 'sheet r))
    (if (and k (> (length (vl-remove-if-not '(lambda (x) (= x k)) nums)) 1))
      (pa:err (pa:msg "check.sheet-twice" (list "marka" marka "sheet" k "kinds" (pa:kind-pl kind))) r))
    (if (and k (or (< k 1) (> k n)))
      (pa:err (pa:msg "check.sheet-too-big" (list "marka" marka "sheet" k "kinds" (pa:kind-pl kind) "n" n)) r)))
  (setq k 1)
  (while (<= k n)
    (if (and (not (member k nums)) (= (length nums) n))
      (pa:err (pa:msg "check.sheet-missing" (list "marka" marka "kind" (pa:kind-of kind) "sheet" k)) (car items)))
    (setq k (1+ k)))
  ;; Аркушів: on every лист; on a специфікація or текстовий документ only on its first аркуш.
  (foreach r items
    (cond
      ((and (pa:get 'total r) (/= (pa:get 'total r) n))
       (pa:err (pa:msg "check.total-wrong" (list "marka" marka "total" (pa:get 'total r) "kinds" (pa:kind-pl kind) "n" n))
               r))
      ((and (null (pa:get 'total r)) (> n 1)
            (or (= kind "list") (= (pa:get 'sheet r) 1)))
       (pa:err (if (or (pa:total-cell-p r) (/= kind "list"))
                 (pa:msg "check.total-empty" (list "marka" marka))
                 (pa:msg "check.no-label" (list "marka" marka "label" (pa:label "total"))))
               r))))
  (vl-sort items '(lambda (a b) (< (cond ((pa:get 'sheet a)) (0)) (cond ((pa:get 'sheet b)) (0))))))

(defun pa:decimal-of (items)
  ;; The десятковий номер of a марка: the first one its рамки, in order, have; nil when none has.
  (vl-some '(lambda (r) (pa:get 'decimal r)) items))

(defun pa:check-decimal (marka items / d without)
  ;; Every рамка of a марка has the same десятковий номер: another one is an error, none a warning.
  (if (setq d (pa:decimal-of items))
    (progn
      (foreach r items
        (cond
          ((null (pa:get 'decimal r)) (setq without (cons r without)))
          ((/= (pa:cyr (pa:get 'decimal r)) (pa:cyr d))
           (pa:err (pa:msg "check.decimal-differs" (list "marka" marka "decimal" (pa:get 'decimal r) "first" d)) r))))
      (if without
        (pa:warn (pa:msg "check.decimal-missing"
                         (list "marka" marka "decimal" d "n" (length without) "where" (pa:where (last without)))))))))

;;; ---- Files ------------------------------------------------------------------

(defun pa:product (marka items)
  ;; What the folder of a марка and all its PDFs are named after: 1ЧП_123.4.567.890, or 1ЧП when none
  ;; of its рамки, items, has a десятковий номер.
  (strcat (pa:file-safe marka)
          (if (pa:decimal-of items) (strcat "_" (pa:file-safe (pa:decimal-of items))) "")))

(defun pa:all-of (marka records)
  ;; The records of a марка, every kind, in the order they are plotted.
  (apply 'append (mapcar '(lambda (k) (pa:of marka k records)) *pa-kinds*)))

(defun pa:slash-safe (m)
  ;; The марка with each / written as _, as its folder and files have it: 1/2П is 1_2П.
  (vl-string-translate "/" "_" m))

(defun pa:kind-file (kind)
  ;; The word of a kind in the PDF names.
  (cond ((= kind "list") (pa:file "sheet")) ((= kind "spec") (pa:file "spec")) ((pa:file "text"))))

(defun pa:file-name (name r unfilled)
  ;; <name> лист NN.pdf, <name> лист NN без заливки.pdf, <name> специфікація NN.pdf or
  ;; <name> текстовий документ NN.pdf, name being the марка's as pa:product gives it
  (strcat name " " (pa:kind-file (pa:get 'kind r)) " " (pa:pad (pa:get 'sheet r))
          (if unfilled (strcat " " (pa:file "unfilled")) "")
          ".pdf"))

(defun pa:ours-p (name marka / w)
  ;; True for the PDFs PDFALL and merge.exe write for this марка (as pa:product names it), also under
  ;; the names of earlier versions (Загальний, лист 1, специфікація лист 1), so a new run clears them.
  (if (= (strcase name) (strcase (strcat marka ".pdf")))
   T
   (if (and (wcmatch (strcase name) "*.PDF")
           (> (strlen name) (+ (strlen marka) 5))
           (= (substr name 1 (1+ (strlen marka))) (strcat marka " ")))
    (progn
      (setq w (mapcar 'pa:lower (pa:words (substr name (+ 2 (strlen marka)) (- (strlen name) (strlen marka) 5)))))
      (or (equal w (pa:words (pa:file "print")))
          (equal w (pa:words (pa:file "general")))
          (equal w (pa:words (pa:file "general-print")))
          (and (= (car w) (pa:file "sheet")) (pa:digits-p (cadr w))
               (or (null (cddr w)) (equal (cddr w) (pa:words (pa:file "unfilled")))))
          (and (= (car w) (pa:file "spec"))
               (setq w (if (= (cadr w) (pa:file "sheet")) (cddr w) (cdr w)))
               (pa:digits-p (car w)) (null (cdr w)))
          (and (equal (reverse (cdr (reverse w))) (pa:words (pa:file "text")))
               (pa:digits-p (last w))))))))

(defun pa:escape (s / out)
  ;; s with wildcard characters escaped for ssget and wcmatch.
  (setq out "")
  (foreach c (vl-string->list s)
    (setq out (strcat out (if (member c (vl-string->list "#@.*?~[]-,`")) "`" "") (chr c))))
  out)

(defun pa:paper-name (size)
  ;; The canonical name of the paper of size (name width height), e.g.
  ;; ISO_full_bleed_A3_(420.00_x_297.00_MM).
  (pa:fill *pdfall-paper* (list "size" (car size) "w" (itoa (cadr size)) "h" (itoa (caddr size)))))

(defun pa:plot (r path / size paper p1 p2)
  ;; Plots one рамка at 1:1 on paper of exactly its size and orientation, which follow from the
  ;; рамка, not from its kind: a лист may be any A size. After the first plot AutoCAD refuses,
  ;; nothing more is plotted (refused, local to c:PDFALL).
  (setq size (pa:paper r)
        paper (pa:paper-name size)
        p1 (trans (pa:get 'll r) 0 1)
        p2 (trans (pa:get 'ur r) 0 1))
  (if (not refused)
    (progn
      (if (findfile path) (vl-file-delete path))
      (princ (strcat "\n  " (vl-filename-base path) "..."))
      (pa:log (list "plot:" path "| device" device "| paper" paper "| window" p1 p2))
      (command "_.-PLOT" "_Y" "Model" device paper)
      ;; -PLOT quits on a paper size the device doesn't know, and every answer after it would run as
      ;; a command ("Неизвестная команда M"). CMDNAMES holds English command names in any language.
      (if (wcmatch (strcase (getvar "CMDNAMES")) "*PLOT*")
        (command "_M" (if (> (cadr size) (caddr size)) "_L" "_P") "_N" "_W" p1 p2
                 "1=1" "_C" "_N" "." "_Y" "_A" path "_N" "_Y")
        (progn
          (pa:log (list "plot: -PLOT quit after the paper size; CMDNAMES" (getvar "CMDNAMES")))
          (setq refused T)
          (pa:err (pa:msg "pdfall.paper-refused" (list "paper" paper "device" device)) r)))
      (cond
        (refused)
        ((findfile path) (setq plotted (1+ plotted)) (pa:log "plot: written"))
        (T (pa:log "plot: no file written") (pa:err (pa:msg "pdfall.cannot-write" (list "path" path)) r))))))

;;; ---- Layers -----------------------------------------------------------------

(defun pa:set-fill (on / d)
  (foreach n fills
    (setq d (pa:layer n))
    (if on
      (pa:layer-set n (abs (cdr (assoc 62 d))) (logand (cdr (assoc 70 d)) (~ 1)))
      (pa:layer-set n (- (abs (cdr (assoc 62 d)))) (cdr (assoc 70 d))))))

(defun pa:hidden-layers (/ out d nm)
  ;; Layers that are off or frozen but hold objects in Model space; their objects would not print.
  (setq d (tblnext "LAYER" T))
  (while d
    (setq nm (cdr (assoc 2 d)))
    (if (and (or (minusp (cdr (assoc 62 d))) (= 1 (logand 1 (cdr (assoc 70 d)))))
             (/= (strcase nm) "DEFPOINTS")
             (not (member nm fills))
             (not (vl-string-search "|" nm))
             (ssget "_X" (list (cons 8 (pa:escape nm)) '(410 . "Model"))))
      (setq out (cons nm out)))
    (setq d (tblnext "LAYER")))
  (reverse out))

;; What a шар заливки should never hold: a лист без заливки is plotted with it off, so all of these
;; would be missing from it and from the PDF for printing.
(setq *pa-not-fills* "TEXT,MTEXT,MULTILEADER,LEADER,DIMENSION,ACAD_TABLE,IMAGE,TOLERANCE")

(defun pa:anchor (e / d)
  ;; The point that places e: a dimension's text, or else e's first point (a text's insertion point,
  ;; a leader's first vertex, a table's or picture's corner).
  (setq d (entget e))
  (cdr (cond ((and (= (cdr (assoc 0 d)) "DIMENSION") (assoc 11 d)) (assoc 11 d)) ((assoc 10 d)))))

(defun pa:fill-content (records / ss i e p r out)
  ;; The texts, dimensions, leaders, tables and pictures on the шари заливки inside the листи of
  ;; records, as ((record ename ...) ...): every one of them would be missing from the лист без
  ;; заливки.
  (if (and fills
           (setq ss (ssget "_X" (list (cons 0 *pa-not-fills*)
                                      (cons 8 (apply 'strcat (cons (pa:escape (car fills))
                                                                   (mapcar '(lambda (n) (strcat "," (pa:escape n))) (cdr fills)))))
                                      '(410 . "Model")))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i)))
            p (pa:anchor e)
            r (if p (vl-some '(lambda (r / ll ur)
                                (setq ll (pa:get 'll r) ur (pa:get 'ur r))
                                (if (and (= (pa:get 'kind r) "list")
                                         (<= (car ll) (car p) (car ur)) (<= (cadr ll) (cadr p) (cadr ur)))
                                 r))
                             records)))
      (if r
        (setq out (if (assoc r out)
                    (subst (append (assoc r out) (list e)) (assoc r out) out)
                    (cons (list r e) out))))))
  (pa:log (list "pdfall: on the fill layers" (mapcar '(lambda (x) (list (pa:get 'marka (car x)) (pa:get 'sheet (car x)) (length (cdr x)))) out)))
  (vl-sort out '(lambda (a b) (if (= (pa:get 'marka (car a)) (pa:get 'marka (car b)))
                                (< (cond ((pa:get 'sheet (car a))) (0)) (cond ((pa:get 'sheet (car b))) (0)))
                                (< (pa:get 'marka (car a)) (pa:get 'marka (car b)))))))

(defun pa:text-layer (/ d)
  ;; *pdfall-text-layer*, made if the drawing hasn't got it, and turned on and thawed.
  (if (null (tblobjname "LAYER" *pdfall-text-layer*))
    (entmake (list '(0 . "LAYER") '(100 . "AcDbSymbolTableRecord") '(100 . "AcDbLayerTableRecord")
                   (cons 2 *pdfall-text-layer*) '(70 . 0) '(62 . 7) '(6 . "Continuous")))
    (progn
      (setq d (pa:layer *pdfall-text-layer*))
      (pa:layer-set *pdfall-text-layer* (abs (cdr (assoc 62 d))) (logand (cdr (assoc 70 d)) (~ 5)))))
  *pdfall-text-layer*)

(defun pa:move-off-fills (enames / to d ld c lw moved)
  ;; Moves enames onto *pdfall-text-layer*, each looking as it did: a colour, linetype or lineweight
  ;; it took from its шар заливки becomes its own. CHPROP, unlike entmod, keeps a dimension tied to
  ;; what it measures. Returns how many were moved; one on a locked layer stays where it is.
  (setq to (pa:text-layer) moved 0)
  (foreach e enames
    (setq d (entget e)
          ld (pa:layer (cdr (assoc 8 d)))
          c (cdr (assoc 420 ld))
          lw (cdr (assoc 370 ld)))
    (command "_.CHPROP" e "")
    (if (member (cdr (assoc 62 d)) '(nil 256))
      (if c
        (command "_C" "_T" (strcat (itoa (lsh c -16)) "," (itoa (logand (lsh c -8) 255)) "," (itoa (logand c 255))))
        (command "_C" (itoa (abs (cdr (assoc 62 ld)))))))
    (if (and (null (assoc 6 d)) (/= (strcase (cdr (assoc 6 ld))) "CONTINUOUS"))
      (command "_LT" (cdr (assoc 6 ld))))
    (if (and (member (cdr (assoc 370 d)) '(nil -1)) lw (>= lw 0))
      (command "_LW" (rtos (/ lw 100.0) 2 2)))
    (command "_LA" to "")
    (if (= (strcase (cdr (assoc 8 (entget e)))) (strcase to))
      (setq moved (1+ moved))
      (pa:log (list "pdfall: could not move" (cdr (assoc 0 d)) "off" (cdr (assoc 2 ld))))))
  moved)

(defun pa:layer-list (names)
  ;; Layer names as they read in a message: Цвет, Колір.
  (vl-string-right-trim ", " (apply 'strcat (mapcar '(lambda (n) (strcat n ", ")) names))))

(defun pa:ask-fill-content (records / found all n move keep stop ans)
  ;; Lists what the шари заливки hold besides fills in the листи of records and asks what to do:
  ;; move it onto *pdfall-text-layer* (the drawing changes and is saved), plot as it is, or stop.
  (if (setq found (pa:fill-content records))
    (progn
      (princ (strcat "\n\n" (pa:msg "pdfall.fill-content" (list "layers" (pa:layer-list fills)))))
      (foreach x found
        (princ (strcat "\n  " (pa:msg "pdfall.fill-content-line"
                                      (list "marka" (pa:get 'marka (car x)) "n" (length (cdr x))
                                            "where" (pa:where (car x)))))))
      (setq move (pa:msg "pdfall.move" nil) keep (pa:msg "pdfall.keep" nil) stop (pa:msg "pdfall.stop" nil))
      (initget (strcat move " " keep " " stop))
      (setq ans (getkword (strcat "\n" (pa:msg "pdfall.fill-ask" (list "layer" *pdfall-text-layer* "move" move
                                                                      "keep" keep "stop" stop)))))
      (pa:log (list "pdfall: fill-content answer" ans))
      (cond
        ((or (null ans) (= ans move))
         (setq all (apply 'append (mapcar 'cdr found))
               n (pa:move-off-fills all))
         (princ (strcat "\n" (pa:msg "pdfall.fill-moved" (list "n" n "layer" *pdfall-text-layer*))))
         (if (/= n (length all))
           (pa:warn (pa:msg "pdfall.fill-not-moved" (list "n" (- (length all) n))))))
        ((= ans keep)
         (pa:warn (pa:msg "pdfall.fill-left" (list "layers" (pa:layer-list fills)))))
        (T (princ (strcat "\n" (pa:msg "pdfall.nothing-plotted" nil))) (exit))))))

;;; ---- The command ------------------------------------------------------------

(defun pa:force-numbers (kind items / nums)
  ;; items in the order PDFNUM numbers them, each with the Аркуш it would get, for plotting despite
  ;; wrong numbers: only the file names follow them, the drawing is left as it is.
  (setq items (pa:in-order kind items)
        nums (pa:sheet-numbers items (length items)))
  (mapcar '(lambda (r k) (pa:put 'sheet k r)) items nums))

(defun pa:force-markas (records / m name out by-title key docs n)
  ;; records, each with a марка that can name its files, for plotting despite problems. A character
  ;; Windows forbids in a file name becomes _. A рамка without a марка is named after the top line
  ;; of its organisation cell, or Без_марки when that is empty too; рамки under one such name whose
  ;; numbers show they are separate documents get _01, _02... Says so in renamed.
  (foreach r records
    (setq m (pa:get 'marka r))
    (cond
      ((null m)
       (setq key (pa:title-name (pa:org-title r)))
       (if (assoc key by-title)
         (setq by-title (subst (append (assoc key by-title) (list r)) (assoc key by-title) by-title))
         (setq by-title (append by-title (list (list key r))))))
      (T
       (setq name (pa:file-safe m))
       (if (/= (pa:slash-safe m) name)
         (setq renamed (cons (pa:msg "pdfall.forced-renamed" (list "marka" m "name" name "where" (pa:where r))) renamed)))
       (setq out (cons (pa:put 'marka name r) out)))))
  (foreach g by-title
    (setq docs (pa:split-documents (cdr g)) n 0)
    (pa:log (list "pdfall: without a marka, title" (car g) "|" (length (cdr g)) "frames in" (length docs) "documents"))
    (foreach d docs
      (setq n (1+ n)
            name (strcat (cond ((car g)) ((pa:file "no-marka"))) (if (cdr docs) (strcat "_" (pa:pad n)) "")))
      (foreach r d
        (setq renamed (cons (pa:msg "pdfall.forced-no-marka" (list "name" name "where" (pa:where r))) renamed)
              out (cons (pa:put 'marka name r) out)))))
  (reverse out))

(defun pa:split-documents (rs / docs placed)
  ;; rs, рамки without a марка under one name, as documents: in position order, each joins the first
  ;; document where no рамка of its kind has the same Аркуш or another Аркушів, else starts a new one.
  (foreach r (vl-sort rs 'pa:position<)
    (setq placed nil
          docs (mapcar '(lambda (d)
                          (if (or placed (vl-some '(lambda (o) (pa:clash-p r o)) d))
                            d
                            (progn (setq placed T) (append d (list r)))))
                       docs))
    (if (not placed) (setq docs (append docs (list (list r))))))
  docs)

(defun pa:clash-p (a b)
  ;; Whether рамки a and b can't be in one document: same kind, and the same Аркуш or another Аркушів.
  (and (= (pa:get 'kind a) (pa:get 'kind b))
       (or (and (pa:get 'sheet a) (= (pa:get 'sheet a) (pa:get 'sheet b)))
           (and (pa:get 'total a) (pa:get 'total b) (/= (pa:get 'total a) (pa:get 'total b))))))

(defun pa:ask-force (/ yes no)
  (setq yes (pa:msg "pdfall.yes" nil) no (pa:msg "pdfall.no" nil))
  (initget (strcat yes " " no))
  (= yes (getkword (strcat "\n\n" (pa:msg "pdfall.force-ask" (list "yes" yes "no" no))))))

(defun pa:run (/ hidden yes no ans r drawing records markas all-markas groups base dir files locked e renamed
                 shown shown-glued keep-sheets want-print names all-names old name merging)
  (if (= 0 (getvar "DWGTITLED"))
    (progn (princ (strcat "\n" (pa:msg "pdfall.unsaved" nil))) (exit)))

  ;; What to make besides the one PDF of each марка (docs/adr/0014).
  (setq keep-sheets (= (pa:setting "Sheets") "1")
        want-print (= (pa:setting "Print") "1"))

  ;; None of the шари заливки chosen is in the drawing: the user ticks the right ones first. Without
  ;; a dialog (as in the console AutoCAD of the tests) PDFALL goes on and warns below. Only the PDF
  ;; for printing needs them.
  (if (and want-print (null fills) (setq ans (pa:settings-dialog 'fills)))
    (if (= ans 0)
      (progn (princ (strcat "\n" (pa:msg "pdfall.cancelled" nil))) (exit))
      (setq fills (pa:fill-layers (pa:fill-names)))))

  (princ (strcat "\n" (pa:msg "reading" (list "cmd" "PDFALL"))))
  (pa:log (list "pdfall: fill layers" fills "| device" device "| plotters" (pa:plotters) "| merge" *pdfall-merge*))
  (setq drawing (pa:read-drawing)
        records (car drawing)
        markas (pa:markas records)
        all-markas markas
        all-names (mapcar '(lambda (m) (pa:product m (pa:all-of m records))) markas))
  ;; With two марки or more the user picks which to plot (docs/adr/0012). The rest is then left
  ;; alone, checks and PDFs, and so are рамки without a марка, which belong to none of the ticked.
  (if (and (cdr markas) (setq ans (pa:pick-dialog markas records)))
    (cond
      ((= ans 'cancel) (princ (strcat "\n" (pa:msg "pdfall.cancelled" nil))) (exit))
      ((/= (length ans) (length markas))
       (setq markas ans
             records (vl-remove-if-not '(lambda (r) (member (pa:get 'marka r) ans)) records)
             drawing (list records nil)))))
  (pa:log (list "pdfall: plotting" markas "of" all-markas))
  (foreach p (cadr drawing) (setq errors (cons p errors)))

  ;; Check each марка.
  ;; Two марки that look the same but are typed with different letters would split one марка in two.
  (foreach m markas
    (foreach other (cdr (member m markas))
      (if (= (pa:cyr m) (pa:cyr other))
        (pa:err (pa:msg "check.lookalike" (list "marka" m "other" other))
                (vl-some '(lambda (r) (if (= (pa:get 'marka r) m) r)) records)))))
  ;; A марка is a folder and the start of every file name. A / in it ("1/2П", for both 1П and
  ;; 2П) is written as _ there; any other character Windows forbids is a typo to fix.
  (foreach m markas
    (if (pa:bad-char (pa:slash-safe m))
      (pa:err (pa:msg "check.bad-char" (list "marka" m "char" (pa:bad-char (pa:slash-safe m))))
              (vl-some '(lambda (r) (if (= (pa:get 'marka r) m) r)) records))))
  ;; A prefix with no space after it ("Джгут1ЧП") was split off by the reader: say where, so the
  ;; drawing gets its space.
  (foreach r records
    (if (and (pa:get 'glued r)
             (not (member (list (pa:get 'marka r) (pa:get 'glued r)) shown-glued)))
      (progn
        (setq shown-glued (cons (list (pa:get 'marka r) (pa:get 'glued r)) shown-glued))
        (pa:warn (pa:msg "pdfall.glued" (list "text" (pa:get 'glued r) "marka" (pa:get 'marka r)
                                              "where" (pa:where r)))))))
  ;; groups: (марка листи специфікації текстові-документи), each kind numbered and checked.
  (foreach m markas
    (setq groups (cons (cons m (mapcar '(lambda (k) (pa:check m k (pa:of m k records))) *pa-kinds*)) groups)))
  (setq groups (reverse groups))
  (foreach g groups (pa:check-decimal (car g) (apply 'append (cdr g))))

  ;; Old drawings have no шар заливки: their листи без заливки come out the same as the filled ones.
  (if (and want-print (null fills))
    (pa:warn (pa:msg "pdfall.no-fill-layer" nil)))
  ;; A рамка a few millimetres off its size, as in old drawings, is plotted at 1:1 all the same.
  (foreach r records
    (if (pa:off-size r)
      (pa:warn (pa:msg "pdfall.off-size" (list "marka" (pa:get 'marka r) "size" (pa:off-size r)
                                               "nominal" (strcat (itoa (cadr (pa:paper r))) "x" (itoa (caddr (pa:paper r))))
                                               "where" (pa:where r))))))
  (if errors
    (progn
      (pa:report-errors (pa:msg "pdfall.fix-first" nil))
      (pa:report-warnings)
      (if (not (pa:ask-force)) (exit))
      ;; Plot anyway: every рамка found, the ones without a марка too, numbered as PDFNUM would.
      (setq records (pa:force-markas (append records (vl-remove 'nil (mapcar 'cdr (cadr drawing)))))
            markas (pa:markas records)
            groups (mapcar '(lambda (m) (cons m (mapcar '(lambda (k) (pa:force-numbers k (pa:of m k records))) *pa-kinds*)))
                           markas)
            forced T errors nil warnings nil)
      (pa:log (list "pdfall: plotting anyway," (length records) "frames as" markas))
      (princ (strcat "\n" (pa:msg "pdfall.forced" nil)))
      (foreach w (reverse renamed) (pa:warn w))))

  ;; Hidden layers would silently drop objects from every PDF.
  (if (setq hidden (pa:hidden-layers))
    (progn
      (princ (strcat "\n\n" (pa:msg "pdfall.hidden-layers" nil)))
      (foreach n hidden (princ (strcat "\n  " n)))
      (setq yes (pa:msg "pdfall.yes" nil) no (pa:msg "pdfall.no" nil))
      (initget (strcat yes " " no))
      (setq ans (getkword (strcat "\n" (pa:msg "pdfall.plot-anyway" (list "yes" yes "no" no)))))
      (if (/= ans yes) (progn (princ (strcat "\n" (pa:msg "pdfall.nothing-plotted" nil))) (exit)))))

  ;; Texts, dimensions and the like on a шар заливки would be missing from the листи без заливки.
  (if want-print (pa:ask-fill-content records))

  (if (/= 0 (getvar "DBMOD")) (command "_.QSAVE"))

  ;; Folders, and the old PDFs of every марка plotted now: also those in the folder it had before its
  ;; десятковий номер was in the name, which merge.exe then removes if nothing else is in it.
  (setq base (strcat (getvar "DWGPREFIX") (pa:file "folder"))
        names (mapcar '(lambda (g) (pa:product (car g) (apply 'append (cdr g)))) groups))
  (vl-mkdir base)
  (foreach g groups
    (setq name (pa:product (car g) (apply 'append (cdr g))))
    (vl-mkdir (strcat base "\\" name))
    (foreach n (if (member (pa:file-safe (car g)) (append names all-names)) (list name) (list name (pa:file-safe (car g))))
      (setq dir (strcat base "\\" n))
      (if (and (/= n name) (vl-file-directory-p dir)) (setq old (cons dir old)))
      (foreach f (vl-directory-files dir "*.pdf" 1)
        (if (pa:ours-p f n) (setq files (cons (strcat dir "\\" f) files))))))
  (foreach path files
    (if (setq e (open path "a")) (close e) (setq locked (cons path locked))))
  (if locked
    (progn
      (princ (strcat "\n\n" (pa:msg "pdfall.files-locked" nil)))
      (foreach path (reverse locked) (princ (strcat "\n  X " path)))
      (exit)))
  (foreach path files (vl-file-delete path))
  (foreach name (vl-directory-files base nil -1)
    (if (not (member name (append '("." "..") names all-names (mapcar 'pa:file-safe all-markas))))
      (pa:warn (pa:msg "pdfall.not-a-marka" (list "folder" (pa:file "folder") "name" name)))))

  ;; Plot: everything with the шар заливки on, then, for printing, every лист again with it off.
  (setq sysvars (append sysvars (mapcar '(lambda (v) (cons v (getvar v))) '("BACKGROUNDPLOT" "OSMODE"))))
  (setvar "BACKGROUNDPLOT" 0)
  (setvar "OSMODE" 0)
  (setq fill-state
    (mapcar '(lambda (n / d) (setq d (pa:layer n)) (list n (cdr (assoc 62 d)) (cdr (assoc 70 d))))
            fills))
  (princ (strcat "\n\n" (pa:msg "pdfall.plotting" nil)))
  (pa:date-add records)
  (pa:set-fill T)
  (mapcar '(lambda (g name)
             (foreach items (cdr g)
               (foreach r items (pa:plot r (strcat base "\\" name "\\" (pa:file-name name r nil))))))
          groups names)
  (if want-print
    (progn
      (pa:set-fill nil)
      (mapcar '(lambda (g name)
                 (foreach r (cadr g) (pa:plot r (strcat base "\\" name "\\" (pa:file-name name r T)))))
              groups names)))
  (pa:date-remove)
  (pa:restore)

  (setq merging (and (not (pa:console-p)) *pdfall-merge* (findfile *pdfall-merge*)))
  (princ (strcat "\n\n" (if (and merging (not keep-sheets))
                           (pa:msg "pdfall.plotted-sheets" (list "n" plotted))
                           (pa:msg "pdfall.plotted" (list "n" plotted "folder" base)))))
  (if errors (pa:report-errors (pa:msg "pdfall.not-plotted" nil)))
  (pa:report-warnings)
  ;; The folder to show once it is done: the марка's own when there is one, else all of them. Nobody
  ;; watches the console AutoCAD the tests run in, so it shows nothing.
  (setq shown (if (and (> plotted 0) (not (pa:console-p))) (pa:shown-folder base names)))
  (pa:log (list "pdfall: folder to open" shown))
  (cond
    ((pa:console-p) (pa:log "pdfall: console AutoCAD, merge.exe not started"))
    (merging
     (princ (strcat "\n" (pa:msg "pdfall.merging" nil)))
     (pa:log (list "pdfall: merging" base))
     (startapp "cmd.exe" (strcat "/c \"\"" *pdfall-merge* "\" "
                                 (pa:merge-args base names forced (or keep-sheets errors) old shown)
                                 "\"")))
    (T
     (if *pdfall-merge* (princ (strcat "\n! " (pa:msg "pdfall.no-merge" (list "path" *pdfall-merge*)))))
     (if shown (startapp "explorer.exe" (strcat "\"" shown "\""))))))

(defun pa:merge-args (base names forced keep old shown)
  ;; merge.exe's arguments after a run that plotted into base:
  ;; --only, once per марка plotted (its folder's name), so the folders of others, of this drawing or
  ;;   of another one next to it, stay as they are;
  ;; --tidy, unless keep: the PDF of every аркуш is deleted once it is in the combined one. Kept when
  ;;   the user wants them, or when some аркуш could not be plotted, so nothing is lost;
  ;; --old, once per folder a марка had before its десятковий номер was in the name: removed if empty;
  ;; --force: the user already chose to go on despite the numbers, so merge.exe needn't ask again;
  ;; --open: merge.exe opens the folder once the combined files are in it.
  (strcat "\"" base "\""
          (apply 'strcat (mapcar '(lambda (m) (strcat " --only \"" m "\"")) names))
          (if keep "" " --tidy")
          (apply 'strcat (mapcar '(lambda (d) (strcat " --old \"" d "\"")) old))
          (if forced " --force" "")
          (if shown (strcat " --open \"" shown "\"") "")))

(defun pa:shown-folder (base names)
  ;; The folder PDFALL opens after a run: the марка's folder when one марка was plotted, else base.
  (if (= (length names) 1) (strcat base "\\" (car names)) base))

(defun pa:console-p ()
  ;; Whether this is the console AutoCAD (accoreconsole), which can't start programs: it has no
  ;; startapp.
  (null startapp))

;; AutoCAD's Plotters folder (the first one, if several are set).
(defun pa:plotters ()
  (car (pa:split (getenv "PrinterConfigDir") ";")))

;; Copy PDFALL.pc3 from *pdfall-home* into the Plotters folder if it isn't there yet.
(defun pa:install-pc3 (/ name)
  (setq name (car *pdfall-devices*))
  (if (and (not (findfile (strcat (pa:plotters) "\\" name)))
           (findfile (strcat *pdfall-home* "\\" name)))
    (vl-file-copy (strcat *pdfall-home* "\\" name) (strcat (pa:plotters) "\\" name))))

(defun c:PDFALL (/ *error* errors warnings fills fill-state sysvars dated plotted device refused forced)
  (defun *error* (msg)
    (pa:date-remove)
    (pa:restore)
    (pa:report-crash "PDFALL" msg)
    (princ))
  (pa:install-pc3)
  (setq plotted 0
        fills (pa:fill-layers (pa:fill-names))
        device (cond ((vl-some '(lambda (n) (if (findfile (strcat (pa:plotters) "\\" n)) n))
                               *pdfall-devices*))
                     ((last *pdfall-devices*))))
  (if (/= device (car *pdfall-devices*))
    (pa:warn (pa:msg "pdfall.no-pc3" (list "pc3" (car *pdfall-devices*) "plotters" (pa:plotters) "home" *pdfall-home*))))
  (setq sysvars (list (cons "CMDECHO" (getvar "CMDECHO"))))
  (setvar "CMDECHO" 0)
  (pa:log-start "PDFALL")
  (pa:run)
  (pa:restore)
  (princ))
