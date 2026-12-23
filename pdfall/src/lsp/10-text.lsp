;;; ---- Марка text -------------------------------------------------------------
;;; PDFALL's string helpers, next to the shared ones of common\lsp\10-text.lsp (pa:msg, pa:split,
;;; pa:lower, pa:file-safe...). Other files may call:
;;;   pa:marka-p pa:marka-error  whether a word looks like a марка, and why it can't be one
;;;   pa:cyr           Latin lookalike letters turned into Cyrillic, to compare title-block texts
;;;   pa:title-name    words as one word that can name a folder and its files
;;;   pa:decimal       a word as a десятковий номер, or nil when it isn't one (docs/adr/0014)

(defun pa:cyr (s)
  ;; Latin letters that look identical to Cyrillic ones, turned into the Cyrillic letter.
  (vl-string-translate (pa:label "lookalike-latin") (pa:label "lookalike-cyrillic") s))

(defun pa:title-name (words / s)
  ;; words as one word that can name a folder and its files, or nil: joined by _, with the characters
  ;; Windows forbids left out, so ДВНЗ "ПДАБА" becomes ДВНЗ_ПДАБА. One word, since merge.exe reads the
  ;; марка of a file as the first word of its name.
  (if words
    (progn
      (setq s (pa:file-safe (apply 'strcat (cons (car words) (mapcar '(lambda (w) (strcat "_" w)) (cdr words))))))
      (while (vl-string-search "__" s) (setq s (vl-string-subst "_" "__" s)))
      (setq s (vl-string-trim "_" s))
      (if (/= s "") s))))

(defun pa:decimal (s / n groups)
  ;; s as a десятковий номер (123.4.567.890, АБВГ.123456.789), or nil: three groups or more of letters
  ;; and digits with dots between, one of them with three digits or more, so a version (V.1.2) isn't
  ;; one, nor is a date. The letters of a document code after it (АБВГ.123456.789СБ) are left out: the
  ;; лист has them and the специфікація doesn't. merge_blueprints.py has the same rule.
  (setq n (strlen s))
  (while (and (> n 0) (pa:letter-p (ascii (substr s n 1)))) (setq n (1- n)))
  (setq s (substr s 1 n) groups (pa:split s "."))
  (if (and (cddr groups)
           (pa:digits-p (substr s n 1))
           (vl-every '(lambda (g) (and (/= g "")
                                       (vl-every '(lambda (c) (or (pa:digit-p c) (pa:letter-p c) (= c 45))) (vl-string->list g))))
                     groups)
           (vl-some '(lambda (g) (> (length (vl-remove-if-not 'pa:digit-p (vl-string->list g))) 2)) groups)
           (not (pa:date-p s)))
    s))

(defun pa:marka-p (s / codes)
  ;; Whether s looks like the usual марка, with a letter and a digit (1ЧП, К2, Х1А1Р), which the
  ;; reader picks out of a name cell wherever it stands. A марка may also be any other word.
  (setq codes (vl-string->list s))
  (and (vl-some 'pa:digit-p codes) (vl-some 'pa:letter-p codes)))

(defun pa:marka-error (s)
  ;; Why s can't be a марка, or nil. A марка is one word of any characters a file name may have
  ;; ("1ЧП", "Лорем"): it begins the name of every PDF, and the name cell is read up to it.
  (cond ((= s "") (pa:msg "paste.marka-empty" nil))
        ((vl-string-search " " s) (pa:msg "paste.marka-bad" nil))
        ((pa:bad-char s) (pa:msg "paste.marka-char" (list "char" (pa:bad-char s))))))
