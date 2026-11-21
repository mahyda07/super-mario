# Git workflow

## Rules

1. `main` always builds and always runs. Nobody pushes to `main` directly.
2. One branch per piece of work: `m7-keyboard`, `m11-goomba`, `fix-camera-edge`.
3. Small commits, clear messages: `Module 7: add key_table and INT 09h handler`.
4. Every commit from your own GitHub account (check `git config user.name` and `user.email`).
5. Pull requests need **one approval from someone other than the author**. The author merges after approval.
6. Merge with **Merge commit** or **Rebase and merge**, not Squash, so everyone's individual commits stay visible in the history.

## Daily routine

```
git switch main
git pull                          # start from the latest main
git switch -c m7-keyboard         # new branch
# ... write code, build, test in DOSBox ...
git add src/keyboard.asm
git commit -m "Module 7: handle E0 prefix for arrow keys"
git fetch origin
git rebase origin/main            # bring in what others merged meanwhile
./build.sh                        # re-check after the rebase
git push -u origin m7-keyboard    # then open the PR on GitHub
```

After the PR is merged: `git switch main && git pull`, and delete the branch.

## Reviewing a PR (10 minutes, not 2 hours)

1. Check out the branch and run `build` (zero warnings).
2. Run `MARIO.COM` in DOSBox: does it still start, and does it return to the DOS prompt with the keyboard working?
3. Skim the comment blocks: inputs on the stack, registers preserved?
4. Ask one question about a line you do not understand. Everyone must be able to explain the whole project in the viva.

## GitHub settings (once, by the repo owner)

Settings, Branches, add a rule for `main`: require a pull request, require 1 approval, allow merge commits and rebase merging, disable squash merging.
Create one Issue per module with its "Done when" test copied from the manual, and assign it.
