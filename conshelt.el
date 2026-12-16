;;; conshelt.el --- Vertico interface for grep-like shell commands -*- lexical-binding: t; -*-

;; Copyright (C) 2026  Leandro Lisboa Penz

;; Author: Leandro Lisboa Penz <lpenz@lpenz.org>
;; Keywords: lisp, bash
;; Version: 0.1
;; Package-Requires: ((emacs "28.1") (consult "1.0") (projectile "0.14.0"))
;; URL: https://github.com/lpenz/conshelt

;; This file is subject to the terms and conditions defined in
;; file 'LICENSE', which is part of this source code package.

;;; Commentary:

;; conshelt provides a Vertico/Consult interface to the shell through the
;; following functions:
;; - conshelt-sh: reads a shell command and interprets the output as
;;   file:line:msg (grep-like).
;; - conshelt-gnuglobal: interprets input as arguments to GNU global,
;;   effectively prefixing the input with "global --result=grep ".
;; - conshelt-rg: interprets input as arguments to ripgrep.
;; - conshelt-projectile-*: conshelt-*-* in the project's directory.

;;; Code:

(require 'consult)
(require 'projectile)
(require 'seq)
(require 'subr-x)

(provide 'conshelt)


;; Options

(defgroup conshelt nil
  "Vertico interface for grep-like shell commands."
  :group 'external)

(defcustom conshelt-wait-for-space nil
  "Only run the shell command when a space is the last character in the input."
  :type 'boolean
  :group 'conshelt)

;; Misc functions

(defun conshelt--filepath (filename)
  "Figure out the path of FILENAME by checking for projectile.
Returns nil if FILENAME doesn't exist."
  (let ((f (if (projectile-project-p)
               (projectile-expand-root filename)
             filename)))
    (if (file-exists-p f)
        f
      nil)))


;; Regex handling

(defvar conshelt--default-regexes
  (list '("\\`\\([^:]+\\):\\([0-9]+\\):" . 2)
        '("\\`\\([^:]+\\):" . 1)
        '("\\`\\(.+\\)$" . 1))
  "Default list of regexes that are matched against the shell output.")

(defun conshelt--match-regexes (str &optional regexes)
  "Try to match STR against each of the REGEXES in turn.
If the regex has 2 elements, return a list with file name and line number;
if the regex has 1 element, return a list with the file name only;
if there is no match, return nil."
  (let* ((res (or regexes conshelt--default-regexes))
         (re-num (seq-find (lambda (regex-num)
                             (and (string-match (car regex-num) str)
                                  (conshelt--filepath (match-string 1 str))))
                           res))
         (num (cdr re-num)))
    (when num
      (string-match (car re-num) str) ;; match again because of projectile
      (cond
       ((= num 2) (list
                   (match-string 1 str)
                   (string-to-number (match-string 2 str))))
       ((= num 1) (list
                   (match-string 1 str)))))))


;; Format functions

(defun conshelt--format-str (str)
  "Format STR if format is known."
  (let ((s (copy-sequence str)))
    (if (string= s "EOF")
        (propertize s 'face 'shadow)
      (let ((matches (or (length (conshelt--match-regexes s)) 0)))
        (when (> matches 0)
          (add-face-text-property
           (match-beginning 1) (match-end 1)
           'compilation-info
           nil s))
        (when (> matches 1)
          (add-face-text-property
           (match-beginning 2) (match-end 2)
           'compilation-line-number
           nil s)))
      s)))

(defun conshelt--lookup (_candidates cand)
  "Lookup function for Consult that formats CAND on demand."
  (when cand
    (conshelt--format-str (copy-sequence cand))))


;; Collection functions

(defun conshelt--create-script (scriptfile dir cmdline)
  "Write to SCRIPTFILE the command to change the directory to DIR, followed by
CMDLINE."
  (write-region "" nil scriptfile nil 0)
  (when dir (write-region (format "cd %s\n" (shell-quote-argument dir)) nil scriptfile t 0))
  (write-region (format "%s\n" cmdline) nil scriptfile t 0)
  (write-region "echo EOF\n" nil scriptfile t 0)
  scriptfile)

(defun conshelt--command (projectile scriptfile prefix input)
  "Build shell command for INPUT.
If PROJECTILE, run command in project directory.  SCRIPTFILE is the temp
script path and PREFIX is pre-pended to the command line."
  (let ((dir (if (and projectile (projectile-project-p))
                 (projectile-project-root)
               nil)))
    (if (or (< (length input) 2)
            (and conshelt-wait-for-space
                 (not (string= " " (substring input -1 nil)))))
        nil
      (conshelt--create-script scriptfile dir (format "%s %s" prefix input))
      (list "bash" scriptfile))))


;; Action functions - return nil if no action taken

(defun conshelt--action (str)
  "Open file in line number if STR format is recognized."
  (when str
    (let* ((matches (conshelt--match-regexes str))
           (num (length matches)))
      (if matches
          (progn
            (find-file (conshelt--filepath (car matches)))
            (when (> num 1)
              (let ((linenum (nth 1 matches)))
                (goto-char (point-min))
                (forward-line (- linenum 1)))))
        (message (format "File not found or unable to parse [%s]" str))))))

;; Main function

(defun conshelt-sh-read (&optional projectile prefix initial)
  "Invoke a subprocess through the shell.
If PROJECTILE, run command in project directory.
PREFIX is pre-pended to the `command-line'; allows pre-defined commands.
INITIAL is used to pre-populate the `command-line'."
  (let ((scriptfile (make-temp-file "conshelt-command.sh.")))
    (unwind-protect
        (let* ((builder (lambda (input)
                          (conshelt--command projectile scriptfile (or prefix "") input)))
               (selected
                (consult--read
                 (consult--process-collection builder
                   :highlight nil)
                 :prompt (format "$ %s" (or prefix ""))
                 :initial (or initial "")
                 :require-match nil
                 :sort nil
                 :category 'conshelt
                 :history 'conshelt-history
                 :lookup #'conshelt--lookup)))
          (when selected
            (conshelt--action selected)))
      (when (file-exists-p scriptfile)
        (delete-file scriptfile)))))

;; API

;;;###autoload
(defun conshelt-sh ()
  "Invoke a subprocess through the shell."
  (interactive)
  (conshelt-sh-read))

;;;###autoload
(defun conshelt-projectile-sh ()
  "Invoke a subprocess through the shell in the project directory."
  (interactive)
  (conshelt-sh-read t))

;;;###autoload
(defun conshelt-ls ()
  "Invoke ls in a subshell."
  (interactive)
  (conshelt-sh-read nil "ls "))

;;;###autoload
(defun conshelt-projectile-ls ()
  "Invoke ls in a subshell in the project directory."
  (interactive)
  (conshelt-sh-read t "ls "))

;;;###autoload
(defun conshelt-grep ()
  "Invoke grep in a subshell."
  (interactive)
  (conshelt-sh-read nil "grep -n "))

;;;###autoload
(defun conshelt-projectile-grep ()
  "Invoke grep in a subshell in the project directory."
  (interactive)
  (conshelt-sh-read t "grep -n "))

;;;###autoload
(defun conshelt-find ()
  "Invoke find in a subshell."
  (interactive)
  (conshelt-sh-read nil "find "))

;;;###autoload
(defun conshelt-projectile-find ()
  "Invoke find in a subshell in the project directory."
  (interactive)
  (conshelt-sh-read t "find "))

;;;###autoload
(defun conshelt-find-grep ()
  "Invoke find for files piped to grep in a subshell."
  (interactive)
  (conshelt-sh-read nil "find . -type f | grep "))

;;;###autoload
(defun conshelt-projectile-find-grep ()
  "Invoke find for files piped to grep in a subshell in the project directory."
  (interactive)
  (conshelt-sh-read t "find . -type f | grep "))

;;;###autoload
(defun conshelt-rg ()
  "Invoke rg in a subshell."
  (interactive)
  (conshelt-sh-read nil "rg -n "))

;;;###autoload
(defun conshelt-projectile-rg ()
  "Invoke rg in a subshell."
  (interactive)
  (conshelt-sh-read t "rg -n "))

;;;###autoload
(defun conshelt-fd ()
  "Invoke fd in a subshell."
  (interactive)
  (conshelt-sh-read nil "fd "))

;;;###autoload
(defun conshelt-projectile-fd ()
  "Invoke fd in a subshell."
  (interactive)
  (conshelt-sh-read t "fd "))

;;;###autoload
(defun conshelt-gnuglobal ()
  "Invoke GNU global in a subshell."
  (interactive)
  (conshelt-sh-read nil "global --result=grep " (thing-at-point 'symbol t)))

;;;###autoload
(defun conshelt-projectile-gnuglobal ()
  "Invoke GNU global in a subshell in the project directory."
  (interactive)
  (conshelt-sh-read t "global --result=grep " (thing-at-point 'symbol t)))

;;;###autoload
(defun conshelt-idutils-gid ()
  "Invoke idutils' gid in a subshell."
  (interactive)
  (conshelt-sh-read nil "gid " (thing-at-point 'symbol t)))

;;;###autoload
(defun conshelt-projectile-idutils-gid ()
  "Invoke idutils' gid in a subshell in the project directory."
  (interactive)
  (conshelt-sh-read t "gid " (thing-at-point 'symbol t)))

;;; conshelt.el ends here
