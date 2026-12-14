;;; ---- Заготовки --------------------------------------------------------------
;;; BPBLANK draws a whole «Рис. N. Заготовка M» figure in one cell of the лист's 3x3 grid: the
;;; caption on top, the wires as coloured bars with their colours named on the left (or a braided
;;; sleeve, cross-hatched, or heat-shrink, a plain rectangle), the length as the dimension's text
;;; (the figure is not to scale), and the виноски: the wire numbers on an ellipse round the wires,
;;; a note at the wires' ends, «У розтягнутому стані» on a sleeve. Which рамка a point is in PDFALL
;;; knows (pdfall:frame-at, ../docs/adr/0003); without it the figure is centred on the point clicked.
;;; BPLEAD puts a short note on a виноска (ТТ, ПМЛ, «Не лудити!»), BPREF the wire numbers with the
;;; рис. of their заготовка under the shelf, as «1,2,3» over «рис.107». Lines and hatches go on
;;; layer 0, as the листи have them (never on a шар заливки, which the листи без заливки leave out),
;;; texts, dimensions and виноски on «Написи». Defines c:BPBLANK, c:BPLEAD and c:BPREF.
;;; tests/run.ps1 also calls:
;;;   bp:grid-cell (pt)         the grid cell around pt as (cx cy w h), world coordinates; nil
;;;                             when pt is in no рамка PDFALL knows
;;;   bp:draw-blank (spec cell) draws a figure in cell; spec is an association list of kind
;;;                             ("wires", "sleeve" or "shrink"), colours (names), length, numbers,
;;;                             strip and note (strings, "" for none), figure and blank (numbers)
;;;   bp:next-blank (pt)        the next Заготовка number for a figure at pt, across the марка
;;;   bp:ref-text (numbers n)   the text of a BPREF виноска: «1,2,3\Pрис.107»

;;; ---- The grid ---------------------------------------------------------------

(defun bp:grid-cell (pt / f n w h i j)
  ;; The рамка is split into *bptools-grid* by *bptools-grid* cells from its outer edge.
  (if (and pdfall:frame-at (setq f (pdfall:frame-at pt)))
    (progn
      (setq n *bptools-grid*
            w (/ (- (caddr f) (car f)) n)
            h (/ (- (cadddr f) (cadr f)) n)
            i (max 0 (min (1- n) (fix (/ (- (car pt) (car f)) w))))
            j (max 0 (min (1- n) (fix (/ (- (cadddr f) (cadr pt)) h)))))
      (bp:log (list "blank: frame" f "cell" i j))
      (list (+ (car f) (* w (+ i 0.5))) (- (cadddr f) (* h (+ j 0.5))) w h))))

;;; ---- Drawing ----------------------------------------------------------------

(defun bp:blank-size (key) (cdr (assoc key *bptools-blank*)))

(defun bp:colour-pairs (c)
  ;; The DXF pairs of a colour: an AutoCAD colour number or (r g b).
  (cond ((numberp c) (list (cons 62 c)))
        (c (list (cons 420 (+ (* 65536 (car c)) (* 256 (cadr c)) (caddr c)))))))

(defun bp:wire-colour (name / i)
  ;; The fill of a wire colour of the labels' list; nil for white and for a colour typed by name.
  (if (setq i (vl-position (strcase name) (mapcar 'strcase (bp:label "colours"))))
    (nth i *bptools-wire-colours*)))

(defun bp:rect (x0 y0 x1 y1) (list (list x0 y0) (list x1 y0) (list x1 y1) (list x0 y1)))

(defun bp:add-outline (pts layer)
  (entmakex (append (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 layer) '(100 . "AcDbPolyline")
                          (cons 90 (length pts)) '(70 . 1) '(43 . 0.0))
                    (mapcar '(lambda (p) (list 10 (car p) (cadr p))) pts))))

(defun bp:add-hatch (pts pattern scale colour layer / angles)
  ;; A hatch inside the polygon pts: "SOLID", "ANSI31" (lines at 45°) or "ANSI37" (crossed), the
  ;; lines 3.175 mm apart at scale 1, as AutoCAD's acadiso.pat has them.
  (setq angles (cond ((= pattern "ANSI31") '(45.0)) ((= pattern "ANSI37") '(45.0 135.0))))
  (entmakex
    (append (list '(0 . "HATCH") '(100 . "AcDbEntity") (cons 8 layer))
            (bp:colour-pairs colour)
            (list '(100 . "AcDbHatch") '(10 0.0 0.0 0.0) '(210 0.0 0.0 1.0) (cons 2 pattern)
                  (cons 70 (if angles 0 1)) '(71 . 0) '(91 . 1) '(92 . 2) '(72 . 0) '(73 . 1) (cons 93 (length pts)))
            (mapcar '(lambda (p) (list 10 (car p) (cadr p))) pts)
            '((97 . 0) (75 . 0) (76 . 1))
            (if angles
              (append (list '(52 . 0.0) (cons 41 scale) '(77 . 0) (cons 78 (length angles)))
                      (apply 'append
                             (mapcar '(lambda (a / r d)
                                        (setq r (* pi (/ a 180.0)) d (* 3.175 scale))
                                        (list (cons 53 a) '(43 . 0.0) '(44 . 0.0) (cons 45 (- (* d (sin r)))) (cons 46 (* d (cos r))) '(79 . 0)))
                                     angles))))
            '((98 . 0)))))

(defun bp:add-ellipse (c a ratio layer)
  ;; An ellipse round c, a high and a × ratio wide.
  (entmakex (list '(0 . "ELLIPSE") '(100 . "AcDbEntity") (cons 8 layer) '(100 . "AcDbEllipse")
                  (list 10 (car c) (cadr c) 0.0) (list 11 0.0 a 0.0) '(210 0.0 0.0 1.0)
                  (cons 40 ratio) '(41 . 0.0) (cons 42 (* 2 pi)))))

(defun bp:ucs (p) (trans (list (car p) (cadr p) 0.0) 0 1))

(defun bp:add-dim (p1 p2 at text)
  ;; A linear dimension in the «Розміри» style on «Написи», from p1 to p2 (world), its line through
  ;; at, with text in place of the measurement: the figures are not to scale.
  (bp:set-var "CLAYER" *bptools-layer*)
  (command "_.DIMLINEAR" "_non" (bp:ucs p1) "_non" (bp:ucs p2) "_T" text "_non" (bp:ucs at))
  (entlast))

(defun bp:dim-style-current (name / old)
  ;; Makes the dimension style name current; returns the one that was.
  (setq old (getvar "DIMSTYLE"))
  (if (/= (strcase old) (strcase name)) (command "_.-DIMSTYLE" "_R" name))
  old)

;;; ---- One figure -------------------------------------------------------------

(defun bp:spec (key spec) (cdr (assoc key spec)))

(defun bp:draw-blank (spec cell / cx cy w h kind layer len shift x0 x1 yc yt yb e n pitch half core
                                 colours numbers strip note y c lx cyl a old)
  (setq cx (car cell) cy (cadr cell) w (caddr cell) h (cadddr cell)
        kind (bp:spec 'kind spec)
        layer "0"
        len (* w (bp:blank-size 'length))
        yc (+ cy (* h 0.35))
        old (bp:dim-style-current *bptools-dim-style*))
  (bp:log (list "blank:" spec "in" cell))
  (bp:set-var "OSMODE" 0)
  (bp:add-text "figure" (bp:figure-text (bp:spec 'figure spec) (strcat (bp:label "blank") " " (itoa (bp:spec 'blank spec))))
               (list cx yc 0.0))
  (if (= kind "wires")
    (progn
      ;; The bars sit right of centre, so the colours' names fit on their left.
      (setq colours (bp:spec 'colours spec) numbers (bp:spec 'numbers spec) strip (bp:spec 'strip spec) note (bp:spec 'note spec)
            pitch (bp:blank-size 'pitch) half (/ (bp:blank-size 'wire) 2.0) core (/ (bp:blank-size 'core) 2.0)
            e (if (/= strip "") (bp:blank-size 'end) 0.0)
            shift (* w 0.06)
            ;; The colours' names stay clear of the рамка's 20 mm binding margin.
            x0 (max (+ (- cx (/ len 2.0)) shift)
                    (+ (- cx (/ w 2.0)) 24.0 e (apply 'max (mapcar '(lambda (c) (bp:text-width "wire" c)) colours))))
            x1 (+ x0 len)
            yt (- yc 20.0) yb (- yt (* pitch (1- (length colours))))
            n 0)
      (foreach name colours
        (setq y (- yt (* pitch n)) n (1+ n) c (bp:wire-colour name))
        (if c (bp:add-hatch (bp:rect x0 (- y half) x1 (+ y half)) "SOLID" 1.0 c layer))
        (bp:add-outline (bp:rect x0 (- y half) x1 (+ y half)) layer)
        (if (> e 0)
          (foreach xs (list (list (- x0 e) x0) (list x1 (+ x1 e)))
            (bp:add-hatch (bp:rect (car xs) (- y core) (cadr xs) (+ y core)) "ANSI31" 0.5 nil layer)
            (bp:add-outline (bp:rect (car xs) (- y core) (cadr xs) (+ y core)) layer)))
        (setq lx (- x0 e 2.0 (/ (bp:text-width "wire" name) 2.0)))
        (bp:add-text "wire" name (list lx y 0.0)))
      (bp:add-dim (list (- x0 e) (+ yt half)) (list (+ x1 e) (+ yt half)) (list cx (+ yt 9.0)) (bp:spec 'length spec))
      (if (> e 0)
        (progn
          (bp:add-dim (list (- x0 e) yb) (list x0 yb) (list (- x0 e) (- yb 8.0)) strip)
          (bp:add-dim (list x1 yb) (list (+ x1 e) yb) (list (+ x1 e) (- yb 8.0)) strip)))
      (if (/= numbers "")
        (progn
          ;; An ellipse round every wire, near their right end, and the numbers on a shelf under it.
          (setq cyl (/ (+ yt yb) 2.0) a (+ (/ (- yt yb) 2.0) 4.0) lx (- x1 (* len 0.2)))
          (bp:add-ellipse (list lx cyl) a 0.4 layer)
          (bp:add-leader *bptools-lead-style* numbers (bp:ucs (list lx (- cyl a))) (bp:ucs (list (- lx 8.0) (- cyl a 8.0))))))
      (if (/= note "")
        (bp:add-leader *bptools-lead-style* note (bp:ucs (list (+ x1 e) (+ yt core))) (bp:ucs (list (+ x1 e 4.0) (+ yt 13.0))))))
    (progn
      ;; A sleeve or heat-shrink: one rectangle, centred.
      (setq x0 (- cx (/ len 2.0)) x1 (+ x0 len)
            yt (- yc 16.0)
            yb (- yt (bp:blank-size (if (= kind "sleeve") 'sleeve 'shrink))))
      (if (= kind "sleeve") (bp:add-hatch (bp:rect x0 yb x1 yt) "ANSI37" 1.0 nil layer))
      (bp:add-outline (bp:rect x0 yb x1 yt) layer)
      (bp:add-dim (list x0 yt) (list x1 yt) (list cx (+ yt 8.0)) (bp:spec 'length spec))
      (if (= kind "sleeve")
        (bp:add-leader *bptools-lead-style* (bp:label "stretched")
                       (bp:ucs (list (- x1 (* len 0.25)) yb)) (bp:ucs (list (+ (- x1 (* len 0.25)) 5.0) (- yb 10.0)))))))
  (bp:dim-style-current old)
  (princ))

;;; ---- Numbers ----------------------------------------------------------------

(defun bp:blank-number (s / word i)
  ;; The number after «Заготовка » in a caption, or nil.
  (setq word (strcat (bp:label "blank") " "))
  (if (setq i (vl-string-search word s))
    (bp:leading-number (substr s (+ i (strlen word) 1)))))

(defun bp:next-blank (pt)
  ;; Every caption in the «Підпис рисунка» style with «Заготовка N» in it counts.
  (bp:next-of pt (vl-remove nil (mapcar '(lambda (e / n) (if (setq n (bp:blank-number (cdr (assoc 1 e)))) (list n (cdr (assoc 10 e)))))
                                        (bp:model (list '(0 . "TEXT,MTEXT") (cons 7 (bp:kind-style "figure"))))))))

;;; ---- BPBLANK ----------------------------------------------------------------

(defun bp:ask-colours (/ colours c s)
  ;; The wires' colours from top to bottom: numbers of the list or names, between commas.
  (setq colours (bp:label "colours") c 0)
  (princ (strcat "\n" (bp:msg "wire.list" nil)))
  (foreach x colours (princ (strcat "\n  " (itoa (setq c (1+ c))) " " x)))
  (setq s (getstring T (strcat "\n" (bp:msg "blank.colours" nil))))
  (mapcar '(lambda (x) (if (and (bp:digits-p x) (<= 1 (atoi x) (length colours))) (nth (1- (atoi x)) colours) x))
          (vl-remove "" (mapcar '(lambda (x) (vl-string-trim " " x)) (bp:split s ",")))))

(defun bp:ask-text (prompt) (vl-string-trim " " (getstring T (strcat "\n" prompt))))

(defun bp:ask-number (prompt n / s)
  ;; A number typed, or n on Enter.
  (setq s (vl-string-trim " " (getstring (strcat "\n" prompt))))
  (if (bp:digits-p s) (atoi s) n))

(defun bp:blank-command (/ kws k kind spec len p cell n m)
  (setq kws (list (bp:msg "blank.kw-wires" nil) (bp:msg "blank.kw-sleeve" nil) (bp:msg "blank.kw-shrink" nil)))
  (initget (bp:join kws " "))
  (setq k (getkword (strcat "\n" (bp:msg "blank.kind" (list "kinds" (bp:join kws "/") "default" (car kws)))))
        kind (nth (if k (vl-position k kws) 0) '("wires" "sleeve" "shrink"))
        spec (list (cons 'kind kind)))
  (if (and (or (/= kind "wires") (setq spec (cons (cons 'colours (bp:ask-colours)) spec)) T)
           (or (/= kind "wires") (bp:spec 'colours spec))
           (/= (setq len (bp:ask-text (bp:msg "blank.length" nil))) ""))
    (progn
      (setq spec (cons (cons 'length len) spec))
      (if (= kind "wires")
        (setq spec (append (list (cons 'numbers (bp:ask-text (bp:msg "blank.numbers" nil)))
                                 (cons 'strip (bp:ask-text (bp:msg "blank.strip" nil)))
                                 (cons 'note (bp:ask-text (bp:msg "blank.note" nil))))
                           spec)))
      (if (setq p (getpoint (strcat "\n" (bp:msg "blank.where" nil))))
        (progn
          (setq p (bp:wcs p))
          (if (not (setq cell (bp:grid-cell p)))
            (progn
              (princ (strcat "\n" (bp:msg "blank.no-grid" nil)))
              (setq cell (list (car p) (cadr p) 140.0 99.0))))
          (setq n (bp:next-figure p)
                n (bp:ask-number (bp:msg "figure.number" (list "n" n)) n)
                m (bp:next-blank p)
                spec (append (list (cons 'figure n) (cons 'blank (bp:ask-number (bp:msg "blank.number" (list "n" m)) m)))
                             spec))
          (bp:draw-blank spec cell))))))

(defun c:BPBLANK () (bp:run "BPBLANK" 'bp:blank-command))

;;; ---- BPLEAD -----------------------------------------------------------------

(defun bp:lead-command (/ marks c last a s b)
  ;; A short note on a виноска, typed or a number of the labels' list; Enter repeats the last one.
  (setq marks (bp:label "marks") c 0 last (car marks))
  (princ (strcat "\n" (bp:msg "lead.list" nil)))
  (foreach x marks (princ (strcat "\n  " (itoa (setq c (1+ c))) " " x)))
  (while (setq a (getpoint (strcat "\n" (bp:msg "lead.arrow" nil))))
    (setq s (vl-string-trim " " (getstring T (strcat "\n" (bp:msg "lead.text" (list "last" last))))))
    (setq s (cond ((= s "") last)
                  ((and (bp:digits-p s) (<= 1 (atoi s) (length marks))) (nth (1- (atoi s)) marks))
                  (s)))
    (if (setq b (getpoint a (strcat "\n" (bp:msg "lead.shelf" nil))))
      (progn (bp:add-leader *bptools-lead-style* s a b) (setq last s)))))

(defun c:BPLEAD () (bp:run "BPLEAD" 'bp:lead-command))

;;; ---- BPREF ------------------------------------------------------------------

(defun bp:ref-text (numbers n) (strcat numbers "\\P" (bp:label "figure-ref") (itoa n)))

(defun bp:caption-near (pt / best d)
  ;; The Рис. number of the caption whose insertion point is nearest pt, within 30 mm; or nil.
  (foreach e (bp:model (list '(0 . "TEXT,MTEXT") (cons 7 (bp:kind-style "figure"))))
    (if (and (wcmatch (cdr (assoc 1 e)) (strcat (bp:label "figure") " #*"))
             (< (setq d (distance (list (car pt) (cadr pt)) (list (cadr (assoc 10 e)) (caddr (assoc 10 e))))) (if best (car best) 30.0)))
      (setq best (list d (bp:leading-number (substr (cdr (assoc 1 e)) (+ 2 (strlen (bp:label "figure")))))))))
  (cadr best))

(defun bp:ref-command (/ a numbers last f b)
  ;; The wire numbers over the shelf and the рис. of their заготовка under it. The figure is clicked
  ;; (its caption) or its number typed; Enter takes the last one.
  (while (setq a (getpoint (strcat "\n" (bp:msg "ref.arrow" nil))))
    (if (/= (setq numbers (vl-string-trim " " (getstring T (strcat "\n" (bp:msg "ref.numbers" nil))))) "")
      (progn
        (initget 128)
        (setq f (getpoint (strcat "\n" (if last (bp:msg "ref.figure-last" (list "n" last)) (bp:msg "ref.figure" nil)))))
        (setq f (cond ((null f) last)
                      ((listp f) (cond ((bp:caption-near (bp:wcs f)))
                                       (T (princ (strcat "\n" (bp:msg "ref.no-caption" nil))) nil)))
                      ((bp:digits-p (vl-string-trim " " f)) (atoi (vl-string-trim " " f)))))
        (if (and f (setq b (getpoint a (strcat "\n" (bp:msg "lead.shelf" nil)))))
          (progn (bp:add-leader *bptools-lead-style* (bp:ref-text numbers f) a b) (setq last f)))))))

(defun c:BPREF () (bp:run "BPREF" 'bp:ref-command))
