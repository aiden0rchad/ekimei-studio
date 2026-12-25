# Security policy

Report a suspected vulnerability through [GitHub private vulnerability reporting](https://github.com/aiden0rchad/ekimei-studio/security/advisories/new). Please don't open a public issue for it.

Say which version you used, how to reproduce the problem and what it could lead to.

## Scope

Ekimei Studio runs entirely on your Mac. It has no accounts, analytics or network code. It reads a bundled database, pictures you choose as operator marks, and its own files in `~/Library/Application Support/Ekimei Studio`. Problems with opening pictures, reading saved files or writing exports are in scope.

Releases are ad-hoc signed and not notarized by Apple. Download them only from this repository's [releases](https://github.com/aiden0rchad/ekimei-studio/releases), and compare the checksum if you want to be sure.
