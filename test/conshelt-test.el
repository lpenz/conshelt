;;; conshelt-test.el --- Tests for conshelt -*- lexical-binding: t; -*-

;; Copyright (C) 2026  Leandro Lisboa Penz

;; Author: Leandro Lisboa Penz <lpenz@lpenz.org>
;; Package-Requires: ((emacs "28.1") (consult "1.0") (projectile "0.14.0") (undercover "0.8.1") (el-mock "1.25.1") (f "0.20.0"))

;; This file is subject to the terms and conditions defined in
;; file 'LICENSE', which is part of this source code package.

(require 'undercover)
(undercover "*.el" (:report-format 'lcov) (:send-report nil))

(require 'el-mock)

(require 'f)

(add-to-list 'load-path (f-parent (f-dirname load-file-name)))

(require 'conshelt)

(setq ert-batch-backtrace-right-margin 8192)

;; Test conshelt--filepath

(ert-deftest conshelt--filepath-noproject ()
  (with-mock
   (stub projectile-project-p => nil)
   (mock (file-exists-p "conshelt.el") => t)
   (should (equal (conshelt--filepath "conshelt.el") "conshelt.el"))))

(ert-deftest conshelt--filepath-inproject ()
  (with-mock
   (stub projectile-project-p => t)
   (stub projectile-expand-root => "/conshelt/conshelt.el")
   (mock (file-exists-p "/conshelt/conshelt.el") => t)
   (should (equal (conshelt--filepath "conshelt.el") "/conshelt/conshelt.el"))))

(ert-deftest conshelt--filepath-nofile ()
  (with-mock
   (stub projectile-project-p => nil)
   (should (equal (conshelt--filepath "nofile") nil))))

(ert-deftest conshelt--create-script-dir ()
  (let ((scriptfile (make-temp-file "conshelt-test.sh.")))
    (should (equal t (file-readable-p (conshelt--create-script scriptfile "/tmp" "ls /"))))
    (let ((size (nth 7 (file-attributes scriptfile))))
      (should (equal t (file-readable-p (conshelt--create-script scriptfile "/tmp" "ls /"))))
      (should (equal size (nth 7 (file-attributes scriptfile)))))
    (delete-file scriptfile)))

(ert-deftest conshelt--create-script-nodir ()
  "Also check that the script is not appended to when created multiple times"
  (let ((scriptfile (make-temp-file "conshelt-test.sh.")))
    (should (equal t (file-readable-p (conshelt--create-script scriptfile nil "ls /"))))
    (let ((size (nth 7 (file-attributes scriptfile))))
      (should (equal t (file-readable-p (conshelt--create-script scriptfile nil "ls /"))))
      (should (equal size (nth 7 (file-attributes scriptfile)))))
    (delete-file scriptfile)))


;; Test top-level functions

(ert-deftest conshelt-top ()
  (with-mock
   (mock (conshelt-sh-read))
   (conshelt-sh)
   (mock (conshelt-sh-read nil *))
   (conshelt-ls)
   (conshelt-grep)
   (conshelt-find)
   (conshelt-find-grep)
   (conshelt-rg)
   (conshelt-fd)
   (mock (conshelt-sh-read nil * "t"))
   (stub thing-at-point => "t")
   (conshelt-gnuglobal)
   (conshelt-idutils-gid)))

(ert-deftest conshelt-top-projectile ()
  (with-mock
   (mock (conshelt-sh-read t))
   (conshelt-projectile-sh)
   (mock (conshelt-sh-read t *))
   (conshelt-projectile-ls)
   (conshelt-projectile-grep)
   (conshelt-projectile-find)
   (conshelt-projectile-find-grep)
   (conshelt-projectile-rg)
   (conshelt-projectile-fd)
   (mock (conshelt-sh-read t * "p"))
   (stub thing-at-point => "p")
   (conshelt-projectile-gnuglobal)
   (conshelt-projectile-idutils-gid)))


;; Test regex functions

(ert-deftest conshelt-regexes ()
  (should (equal
           (conshelt--match-regexes "conshelt.el:5: ok")
           (list "conshelt.el" 5)))
  (should (equal
           (conshelt--match-regexes "conshelt.el: ok")
           (list "conshelt.el")))
  (should (equal
           (conshelt--match-regexes "conshelt.el")
           (list "conshelt.el")))
  (should (equal
           (conshelt--match-regexes "zxcv:5: no file")
           nil)))


;; Test format functions

(ert-deftest conshelt--format-str-eof ()
  (let ((s (conshelt--format-str "EOF")))
    (should (equal s "EOF"))
    (should (eq (get-text-property 0 'face s) 'shadow))))

(ert-deftest conshelt--format-str-fileline ()
  (let ((s (conshelt--format-str "conshelt.el:5: ok")))
    (should (equal s "conshelt.el:5: ok"))
    (should (eq (get-text-property 0 'face s) 'compilation-info))
    (should (eq (get-text-property 12 'face s) 'compilation-line-number))))

(ert-deftest conshelt--format-str-fileonly ()
  (let ((s (conshelt--format-str "conshelt.el: ok")))
    (should (equal s "conshelt.el: ok"))
    (should (eq (get-text-property 0 'face s) 'compilation-info))))

(ert-deftest conshelt--lookup-formats ()
  (let ((s (conshelt--lookup nil "conshelt.el:5: ok")))
    (should (equal s "conshelt.el:5: ok"))
    (should (eq (get-text-property 0 'face s) 'compilation-info))))


;; Test conshelt--action

(ert-deftest conshelt--action-noline ()
  (with-mock
   (mock (find-file (expand-file-name "conshelt.el")) => nil)
   (should (equal (conshelt--action "conshelt.el") nil))))

(ert-deftest conshelt--action-line ()
  (with-mock
   (mock (projectile-project-p) => nil)
   (mock (file-exists-p "conshelt.el") => t)
   (mock (find-file "conshelt.el") => nil)
   (mock (goto-char 1) => nil)
   (mock (forward-line 4) => nil)
   (should (equal (conshelt--action "conshelt.el:5: ok") nil))))

(ert-deftest conshelt--action-nofile ()
  (with-mock
   (mock (message "File not found or unable to parse [x.el]") => nil)
   (should (equal (conshelt--action "x.el") nil))))


;; Test conshelt--command

(ert-deftest conshelt--command-shortstr ()
  (with-mock
   (mock (projectile-project-p) => nil)
   (should (equal (conshelt--command t "" "" "l") nil))))

(ert-deftest conshelt--command-builds ()
  (with-mock
   (mock (projectile-project-p) => t)
   (mock (projectile-project-root) => "/")
   (mock (conshelt--create-script "/tmp/script" "/" "ls conshelt.el") => nil)
   (should (equal (conshelt--command t "/tmp/script" "ls" "conshelt.el")
                  '("bash" "/tmp/script")))))

(ert-deftest conshelt--command-waitspace1 ()
  (let ((conshelt-wait-for-space t))
    (with-mock
     (mock (projectile-project-p) => nil)
     (should (equal (conshelt--command t "" "" "ls") nil)))))

(ert-deftest conshelt--command-waitspace2 ()
  (let ((conshelt-wait-for-space t))
    (with-mock
     (mock (projectile-project-p) => nil)
     (mock (conshelt--create-script "/tmp/script" nil " ls ") => nil)
     (should (equal (conshelt--command t "/tmp/script" "" "ls ")
                    '("bash" "/tmp/script"))))))

;; Test conshelt-sh-read

(ert-deftest conshelt-sh-read ()
  (with-mock
   (stub make-temp-file => "/tmp/conshelt-script")
   (stub consult--process-collection => '("conshelt.el:5: ok"))
   (mock (consult--read * :prompt "$ " :initial "" :require-match nil :sort nil
                        :category 'conshelt :history 'conshelt-history
                        :lookup #'conshelt--lookup)
         => "conshelt.el:5: ok")
   (mock (conshelt--action "conshelt.el:5: ok") => nil)
   (mock (file-exists-p "/tmp/conshelt-script") => nil)
   (should (equal (conshelt-sh-read nil "" "") nil))))

;;; conshelt-test.el ends here
