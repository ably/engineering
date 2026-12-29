#!/usr/bin/env bash
#
# Retire a GitHub repository: stop its automation, close its open pull
# requests and issues, fix its About box, deprecate its npm package and
# archive it. Dry run unless --apply is given.
#
# Checklist and texts: best-practices/retiring-repositories.md

set -euo pipefail

usage() {
  cat <<'EOF'
Usage: retire-repo.sh OWNER/REPO [options]

Without --apply, reports what it would do and changes nothing.

Options:
  --apply                  Make the changes.
  --comments DIR           Closing comments. DIR/pr.md and DIR/issue.md are the
                           defaults; DIR/pr-123.md or DIR/issue-45.md replace
                           them for one item. {author} becomes @login.
                           Put <!-- reason: completed --> in an issue comment
                           to close it as completed rather than not planned.
                           Put <!-- keep open --> (a note may follow "open")
                           in an item's own file to leave it open on purpose.
  --description TEXT       New About description.
  --homepage URL           New About homepage.
  --npm-package NAME       Deprecate every version of NAME on npm.
  --npm-message TEXT       The deprecation message (required with --npm-package).
  --disable-pages          Turn off GitHub Pages.
  --search TEXT            Text to search Ably's code for, to find inbound links.
                           Default: github.com/OWNER/REPO
  --until-readme           Stop automation, then exit, so the README pull
                           request can merge without workflows running.
                           Run again without it to finish.
  --no-archive             Do everything except archive.
  --skip-readme-check      Archive even if the README has no archive banner.
  -h, --help               Show this help.

Needs gh (signed in, with admin on the repository) and jq; npm for
--npm-package. The REST API cannot unarchive: if the repository is
archived, unarchive it in Settings first.
EOF
}

die() { printf 'error: %s\n' "$*" >&2; exit 1; }
say() { printf '%s\n' "$*"; }
step() { printf '\n== %s\n' "$*"; }

REPO=""
APPLY=0
COMMENTS_DIR=""
DESCRIPTION=""
HOMEPAGE=""
NPM_PACKAGE=""
NPM_MESSAGE=""
DISABLE_PAGES=0
SEARCH=""
UNTIL_README=0
ARCHIVE=1
README_CHECK=1

while [ $# -gt 0 ]; do
  case "$1" in
    --apply) APPLY=1 ;;
    --comments) COMMENTS_DIR="${2:?--comments needs a directory}"; shift ;;
    --description) DESCRIPTION="${2:?--description needs text}"; shift ;;
    --homepage) HOMEPAGE="${2:?--homepage needs a URL}"; shift ;;
    --npm-package) NPM_PACKAGE="${2:?--npm-package needs a name}"; shift ;;
    --npm-message) NPM_MESSAGE="${2:?--npm-message needs text}"; shift ;;
    --disable-pages) DISABLE_PAGES=1 ;;
    --search) SEARCH="${2:?--search needs text}"; shift ;;
    --until-readme) UNTIL_README=1 ;;
    --no-archive) ARCHIVE=0 ;;
    --skip-readme-check) README_CHECK=0 ;;
    -h|--help) usage; exit 0 ;;
    -*) die "unknown option $1 (see --help)" ;;
    *) [ -z "$REPO" ] || die "one repository at a time"; REPO="$1" ;;
  esac
  shift
done

[ -n "$REPO" ] || { usage >&2; exit 2; }
[[ "$REPO" == */* ]] || die "give the repository as OWNER/REPO"
OWNER="${REPO%%/*}"
[ -z "$NPM_PACKAGE" ] || [ -n "$NPM_MESSAGE" ] || die "--npm-package needs --npm-message"
[ -z "$COMMENTS_DIR" ] || [ -d "$COMMENTS_DIR" ] || die "no such directory: $COMMENTS_DIR"
command -v gh >/dev/null || die "gh is not installed"
command -v jq >/dev/null || die "jq is not installed"
[ -z "$NPM_PACKAGE" ] || command -v npm >/dev/null || die "npm is not installed"

# Run a mutating command, or show it in a dry run.
run() {
  if [ "$APPLY" = 1 ]; then
    "$@"
  else
    printf '  would run:'; printf ' %q' "$@"; printf '\n'
  fi
}

# Print the comment for one item: DIR/<kind>-<n>.md, else DIR/<kind>.md.
comment_for() {
  local kind="$1" number="$2" author="$3" file
  file="$COMMENTS_DIR/$kind-$number.md"
  [ -f "$file" ] || file="$COMMENTS_DIR/$kind.md"
  [ -f "$file" ] || return 1
  sed "s/{author}/@$author/g" "$file"
}

keeps_open() {
  grep -q '<!-- keep open' <<<"$1"
}

is_bot() {
  case "$1" in
    app/*|*\[bot\]|dependabot|renovate) return 0 ;;
    *) return 1 ;;
  esac
}

FAILURES=0

step "Repository"
INFO="$(gh repo view "$REPO" --json isArchived,viewerPermission,description,homepageUrl,visibility)" \
  || die "cannot read $REPO"
ARCHIVED="$(jq -r .isArchived <<<"$INFO")"
say "  visibility:  $(jq -r .visibility <<<"$INFO")"
say "  archived:    $ARCHIVED"
say "  description: $(jq -r '.description // ""' <<<"$INFO")"
say "  homepage:    $(jq -r '.homepageUrl // ""' <<<"$INFO")"
[ "$(jq -r .viewerPermission <<<"$INFO")" = ADMIN ] || die "you need admin on $REPO"

if [ "$ARCHIVED" = true ]; then
  if [ "$APPLY" = 1 ]; then
    die "$REPO is archived. Unarchive it in https://github.com/$REPO/settings (Danger Zone), then run this again."
  fi
  say "  Archived: the rest is a report. Unarchive it in Settings before --apply."
fi

step "Automation"
ACTIONS="$(gh api "repos/$REPO/actions/permissions" --jq .enabled 2>/dev/null || echo unknown)"
say "  Actions enabled: $ACTIONS"
[ "$ACTIONS" = false ] || run gh api --silent -X PUT "repos/$REPO/actions/permissions" -F enabled=false

if gh api --silent "repos/$REPO/vulnerability-alerts" 2>/dev/null; then
  say "  Dependabot alerts: on"
  run gh api --silent -X DELETE "repos/$REPO/automated-security-fixes"
  run gh api --silent -X DELETE "repos/$REPO/vulnerability-alerts"
else
  say "  Dependabot alerts: off"
fi

if gh api --silent "repos/$REPO/contents/.github/dependabot.yml" 2>/dev/null \
  || gh api --silent "repos/$REPO/contents/.github/dependabot.yaml" 2>/dev/null; then
  say "  WARN: .github/dependabot.yml exists. Delete it in the README pull request, or version updates keep coming."
fi

if gh api --silent "repos/$REPO/pages" 2>/dev/null; then
  if [ "$DISABLE_PAGES" = 1 ]; then
    say "  GitHub Pages: on"
    run gh api --silent -X DELETE "repos/$REPO/pages"
  else
    say "  WARN: GitHub Pages is on. Pass --disable-pages unless it still serves something."
  fi
fi

if [ "$UNTIL_README" = 1 ]; then
  step "Stopped before the README"
  say "  Merge the README pull request, then run this again without --until-readme."
  exit 0
fi

step "README"
README_OK=0
README_TOP="$(gh api "repos/$REPO/readme" --jq .content 2>/dev/null | base64 --decode 2>/dev/null | sed -n '1,20p' || true)"
if grep -qi 'archived' <<<"$README_TOP"; then
  README_OK=1
  say "  The first 20 lines mention the archive."
else
  say "  WARN: the README does not say the repository is archived in its first 20 lines."
fi

step "Pull requests"
PRS="$(gh pr list -R "$REPO" --state open --limit 500 --json number,author,title)"
say "  open: $(jq length <<<"$PRS")"
while IFS=$'\t' read -r number author title; do
  [ -n "$number" ] || continue
  say "  #$number @$author: $title"
  if is_bot "$author"; then
    run gh pr close "$number" -R "$REPO"
  elif [ -z "$COMMENTS_DIR" ]; then
    say "    no --comments given: left open"
    FAILURES=$((FAILURES + 1))
  elif body="$(comment_for pr "$number" "$author")"; then
    if keeps_open "$body"; then
      say "    kept open: its comment file says <!-- keep open -->"
    else
      run gh pr close "$number" -R "$REPO" --comment "$body"
    fi
  else
    say "    no $COMMENTS_DIR/pr.md or pr-$number.md: left open"
    FAILURES=$((FAILURES + 1))
  fi
done < <(jq -r '.[] | [.number, .author.login, .title] | @tsv' <<<"$PRS")

step "Issues"
if ! ISSUES="$(gh issue list -R "$REPO" --state open --limit 500 --json number,author,title 2>/dev/null)"; then
  say "  issues are turned off"
  ISSUES="[]"
fi
say "  open: $(jq length <<<"$ISSUES")"
while IFS=$'\t' read -r number author title; do
  [ -n "$number" ] || continue
  say "  #$number @$author: $title"
  if [ -n "$COMMENTS_DIR" ] && body="$(comment_for issue "$number" "$author")"; then
    if keeps_open "$body"; then
      say "    kept open: its comment file says <!-- keep open -->"
      continue
    fi
    reason="not planned"
    grep -q '<!-- reason: completed -->' <<<"$body" && reason="completed"
    run gh issue close "$number" -R "$REPO" --reason "$reason" --comment "$body"
  else
    say "    no closing comment for this issue: left open"
    FAILURES=$((FAILURES + 1))
  fi
done < <(jq -r '.[] | [.number, .author.login, .title] | @tsv' <<<"$ISSUES")

step "About box"
EDIT=()
[ -z "$DESCRIPTION" ] || EDIT+=(--description "$DESCRIPTION")
[ -z "$HOMEPAGE" ] || EDIT+=(--homepage "$HOMEPAGE")
if [ "${#EDIT[@]}" -gt 0 ]; then
  run gh repo edit "$REPO" "${EDIT[@]}"
else
  say "  unchanged (no --description or --homepage)"
fi

if [ -n "$NPM_PACKAGE" ]; then
  step "npm"
  current="$(npm view "$NPM_PACKAGE" deprecated 2>/dev/null || true)"
  say "  $NPM_PACKAGE deprecated: ${current:-no}"
  if [ "$current" != "$NPM_MESSAGE" ]; then
    run npm deprecate "$NPM_PACKAGE" "$NPM_MESSAGE" || FAILURES=$((FAILURES + 1))
  fi
fi

step "Inbound links"
SEARCH="${SEARCH:-github.com/$REPO}"
say "  Code in $OWNER that mentions $SEARCH (archived repositories and forks are not searched):"
gh search code "$SEARCH" --owner "$OWNER" --limit 100 --json repository,path \
  --jq ".[] | select(.repository.nameWithOwner != \"$REPO\") | \"  \(.repository.nameWithOwner)/\(.path)\"" \
  2>/dev/null | sort -u || say "  (search failed)"
say "  Also check docs sites, package registries, Context7 and DeepWiki by hand."

step "Archive"
if [ "$ARCHIVE" = 0 ]; then
  say "  skipped (--no-archive)"
elif [ "$FAILURES" -gt 0 ]; then
  say "  not archiving: $FAILURES item(s) above need attention"
elif [ "$README_CHECK" = 1 ] && [ "$README_OK" = 0 ]; then
  say "  not archiving: merge the README pull request first, or pass --skip-readme-check"
  FAILURES=$((FAILURES + 1))
elif [ "$ARCHIVED" = true ]; then
  say "  already archived"
else
  run gh repo archive "$REPO" --yes
fi

if [ "$APPLY" = 1 ]; then
  step "Result"
  say "  open pull requests: $(gh pr list -R "$REPO" --state open --json number --jq length)"
  say "  open issues:        $(gh issue list -R "$REPO" --state open --json number --jq length 2>/dev/null || echo "issues turned off")"
  say "  archived:           $(gh repo view "$REPO" --json isArchived --jq .isArchived)"
fi

[ "$FAILURES" = 0 ]
