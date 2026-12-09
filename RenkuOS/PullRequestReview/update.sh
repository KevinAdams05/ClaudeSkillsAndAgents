#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Keep this skill in step with its home on GitHub.
#
# usage: update.sh            check: print one status line, change nothing
#        update.sh apply <commit>
#                             install the skill's files from <commit> (the one
#                             the check named), after the reviewer said yes
#
# The check compares the git blob hash of every file here with the files in
# the repository's main branch, so it needs no version file and also notices
# a local edit. It never blocks a review: when GitHub can't be reached it says
# "skipped" and exits 0. Set RENKU_REVIEW_NO_UPDATE=1 to turn it off.
# Works with bash 3.2 and BSD userland.
set -euo pipefail

UPSTREAM_REPO=KevinAdams05/ClaudeSkillsAndAgents
UPSTREAM_DIR=RenkuOS/PullRequestReview
here=$(cd "$(dirname "$0")" && pwd)

say() { echo "update.sh: $*"; }
skip() { say "SKIPPED ($*); reviewing with the installed version"; exit 0; }

# Upstream files at <commit>, as "<mode> <blob> <name>" lines.
remote_files() {
	gh api "repos/$UPSTREAM_REPO/git/trees/$1?recursive=1" --jq \
		".tree[] | select(.type == \"blob\" and (.path | startswith(\"$UPSTREAM_DIR/\")))
		| \"\(.mode) \(.sha) \(.path | ltrimstr(\"$UPSTREAM_DIR/\"))\"" 2>/dev/null
}

case "${1:-check}" in
check)
	[ "${RENKU_REVIEW_NO_UPDATE:-}" = 1 ] && skip "RENKU_REVIEW_NO_UPDATE=1"
	command -v gh >/dev/null || skip "gh is not installed"
	commit=$(gh api "repos/$UPSTREAM_REPO/commits/main" --jq .sha 2>/dev/null) \
		|| skip "could not reach GitHub"
	files=$(remote_files "$commit") || skip "could not list the upstream files"
	[ -n "$files" ] || skip "no files upstream at $UPSTREAM_DIR"

	changed=
	while read -r mode blob name; do
		if [ ! -f "$here/$name" ]; then
			changed="$changed $name(new)"
		elif [ "$(git hash-object "$here/$name")" != "$blob" ]; then
			changed="$changed $name"
		fi
	done <<< "$files"

	if [ -z "$changed" ]; then
		say "UP TO DATE (${commit:0:10})"
		exit 0
	fi
	say "UPDATE AVAILABLE: ${commit:0:10} differs in:$changed"
	echo "Latest changes to the skill:"
	gh api "repos/$UPSTREAM_REPO/commits?sha=$commit&path=$UPSTREAM_DIR&per_page=3" \
		--jq '.[] | "  \(.sha[0:10]) \(.commit.committer.date[0:10]) \(.commit.message | split("\n")[0])"' \
		2>/dev/null || true
	echo "To install it: $here/update.sh apply $commit"
	;;
apply)
	commit=${2:-}
	case "$commit" in ''|*[!0-9a-f]*) say "usage: update.sh apply <commit>" >&2; exit 1 ;; esac
	files=$(remote_files "$commit") && [ -n "$files" ] \
		|| { say "could not list the files at $commit" >&2; exit 1; }

	# Download everything first, so a failure leaves the installed skill alone.
	new=$(mktemp -d "${TMPDIR:-/tmp}/renku-review-update.XXXXXX")
	while read -r mode blob name; do
		mkdir -p "$new/$(dirname "$name")"
		gh api -H 'Accept: application/vnd.github.raw' \
			"repos/$UPSTREAM_REPO/contents/$UPSTREAM_DIR/$name?ref=$commit" \
			> "$new/$name" \
			|| { say "download of $name failed; nothing changed" >&2; exit 1; }
		[ "$(git hash-object "$new/$name")" = "$blob" ] \
			|| { say "$name does not match its hash; nothing changed" >&2; exit 1; }
		[ "$mode" = 100755 ] && chmod +x "$new/$name"
	done <<< "$files"

	# Keep the old files outside the skills folder, so a backup is never
	# loaded as a second skill.
	backup=$(mktemp -d "${TMPDIR:-/tmp}/renku-review-backup.XXXXXX")
	cp -Rp "$here/." "$backup/"
	cp -Rp "$new/." "$here/"
	rm -rf "$new"
	say "UPDATED to ${commit:0:10}. Old files saved in $backup"
	extra=$(cd "$here" && find . -type f | sed 's|^\./||' | while read -r f; do
		grep -qxF "$f" <<< "$(cut -d' ' -f3- <<< "$files")" || echo "$f"; done)
	[ -z "$extra" ] || say "not part of the upstream skill (left as they are): $(echo $extra)"
	;;
*)
	say "usage: update.sh [check | apply <commit>]" >&2
	exit 1
	;;
esac
