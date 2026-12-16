# conshelt

[![CI](https://github.com/lpenz/conshelt/workflows/CI/badge.svg)](https://github.com/lpenz/conshelt/actions)
[![coveralls](https://coveralls.io/repos/github/lpenz/conshelt/badge.svg?branch=main)](https://coveralls.io/github/lpenz/conshelt?branch=main)

**conshelt** provides an interactive command line where you can
navigate the resulting file names and line numbers using
[Vertico](https://github.com/minad/vertico) and
[Consult](https://github.com/minad/consult).

It is the Vertico-based counterpart to
[counshell](https://github.com/lpenz/counshell), which provides the same idea
for Ivy.

## Installation

No package installation is available yet. Just clone this repository
in your installation path.

You should also create bindings to the top-level function you want to
use. For example:

```elisp
(global-set-key (kbd "<C-C> e b") 'conshelt-sh)
(global-set-key (kbd "<C-C> e e") 'conshelt-projectile-sh)
(global-set-key (kbd "<C-C> e f") 'conshelt-projectile-find-grep)
(global-set-key (kbd "<C-C> e s") 'conshelt-projectile-rg)
(global-set-key (kbd "<C-C> e g") 'conshelt-projectile-grep)
(global-set-key (kbd "<C-C> e b") 'conshelt-projectile-gnuglobal)
(global-set-key (kbd "<C-C> e i") 'conshelt-projectile-idutils-gid)
```

`conshelt-sh` is the function that lets you type the whole shell
command. The other functions will add a template command-line and
allow you to complete it interactively.

## Usage

When in *conshelt*, whatever you type ends up being executed using
the shell. The output of that is captured and presented to the user
as Vertico/Consult completions for file names and line numbers (if
possible).

Be aware that several partial commands will be executed while you
type, which might get "interesting" if your command has side-effects.
For instance, if the command requires you to type the name of a file
that is created, files with partial names can end up being created.

Set `conshelt-wait-for-space` to `t` to delay execution until the
input ends with a space.
