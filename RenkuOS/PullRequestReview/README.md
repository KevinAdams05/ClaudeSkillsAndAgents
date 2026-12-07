# renkuos-pr-review

A Claude Code skill that reviews one RenkuOS/Source pull request against
[REVIEW.md](https://github.com/RenkuOS/PlanAndGovernance/blob/main/REVIEW.md),
[CONTRIBUTING.md](https://github.com/RenkuOS/PlanAndGovernance/blob/main/CONTRIBUTING.md),
[DECISIONS.md](https://github.com/RenkuOS/PlanAndGovernance/blob/main/DECISIONS.md), and the
[engineering charter](https://github.com/RenkuOS/PlanAndGovernance/blob/main/engineering-charter.md).
It fetches their current text on every run. It posts nothing to GitHub and builds nothing.

**Needs:** Claude Code, git 2.38 or later, the GitHub CLI (`gh auth login`), and a full clone of
RenkuOS/Source. It leaves your branches and working tree alone. It fetches into
`refs/renku-review/`.

**Install:** copy this folder to `~/.claude/skills/renkuos-pr-review`, and then start a new session.

**Use**, from inside your clone:

    /renkuos-pr-review 715          review #715
    /renkuos-pr-review 715 full     review the code even if the submission is incomplete

The draft comment is a draft. Read the cited lines before you post any of it.

**Clean up:** `git for-each-ref --format='delete %(refname)' refs/renku-review | git update-ref --stdin`
