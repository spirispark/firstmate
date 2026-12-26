# How this evidence was produced (disposable, torn down)

The product was driven on a throwaway Linux container that models the reported host:
an Android/Termux phone has no `/tmp` and exports `TMPDIR=$PREFIX/tmp`.

* container image `ci-runner:2.338.2-tools-v6` (Ubuntu 24.04, bash 5.2, git, codex-cli 0.147.0);
  `apt-get install tmux` added tmux 3.4
* `rm -rf /tmp` after the install, `TMPDIR=/root/tmp`, `HOME=/root` -> a host with no `/tmp`
* the change under test was mounted read-only at `/app` (`docker run -v "$PWD":/app:ro`);
  the pre-fix tree (`git archive ed7ea46`) was extracted to `/oldtree` for the regression proof
* a disposable firstmate home (`/lab/primary`, minted with `bin/fm-lab-home.sh create`) and a
  disposable second mate home (`/lab/mate`, seeded marker + AGENTS.md + bin/ + a git repo)
* the real `bin/fm-spawn.sh` / `bin/fm-teardown.sh` ran inside the container; the second mate
  was launched on a private tmux server (`TMUX_TMPDIR=/root/tmp/tmuxlab`), never the host's
* the container (`fm-termux-lab`) and its tmux server were removed at the end of the turn

`termux-host-temp-base-scenarios.txt` holds the verbatim transcript of every section.
