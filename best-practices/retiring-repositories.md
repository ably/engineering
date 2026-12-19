# Retiring a Repository

Retire a repository when it stops being where the work happens: its code moved to another repository, or the project ended.

Archiving alone is not retiring. It makes the repository read-only, but it leaves the README telling visitors to clone and contribute, leaves pull requests and issues open with no answer, and leaves published packages looking maintained. All of those reach people outside Ably, who can't see the Slack thread where the move was agreed.

## Checklist

Do these in order. [`scripts/retire-repo.sh`](../scripts/retire-repo.sh) does steps 3 to 7 and 9, and reports on steps 2 and 8.

1. **Decide where things go.**
   Name the new home of the source (repository and path), and the public route for reporting problems: an issue tracker, a feedback form, or [Ably support](https://ably.com/support).
   If the new home is private, outsiders need that public route, because links to it will 404 for them.
2. **Replace the README.**
   Open with the [banner](#readme-banner): archived, where the source went, how to report a problem.
   Delete setup and contribution instructions that only worked here.
   Add the same two lines to the top of `CONTRIBUTING.md`, `MAINTAINERS.md` and any other file that describes how to contribute.
   Delete `.github/dependabot.yml` in the same pull request.
3. **Stop automation before you merge anything.**
   Turn off Actions, so merging the README doesn't run deploys or review apps.
   Turn off Dependabot alerts and security updates.
   Turn off GitHub Pages unless it still serves something people use.
4. **Close pull requests.**
   Bot pull requests (Dependabot, Renovate) close without a comment.
   Every other pull request gets the [standard comment](#pull-request-comment), tagging its author.
   If the change was already re-raised in the new home, link it.
5. **Close issues.**
   Answer each one first. People outside Ably get a real reply, not a template: either the fix, or where the problem is now tracked.
   Use the [standard comment](#issue-comment) for the rest.
   Don't link private repositories or Jira tickets in replies to outsiders.
6. **Fix the About box.**
   Start the description with "Archived:" and say where the source went.
   Point the homepage at the live product or docs, or at the new repository if it's public.
7. **Deprecate published packages.**
   For npm, `npm deprecate <package> "<message>"` deprecates every version. Say what replaces it.
   For other registries, publish a final release whose README points to the replacement.
8. **Fix inbound links.**
   Search Ably's code for links to the repository, and fix any that tell people to clone it or open issues there: other READMEs, `CONTRIBUTING.md` files, docs pages, package `repository` fields.
   Check AI indexes too ([Context7](https://context7.com), [DeepWiki](https://deepwiki.com)), which keep serving an archived repository to coding agents.
9. **Archive.**
   `gh repo archive OWNER/REPO --yes`, then check that nothing is left open.

## If the repository is already archived

GitHub's REST API can archive a repository but cannot unarchive one.
Unarchive it in **Settings → General → Danger Zone → Unarchive this repository**, then work through the checklist in one sitting and archive it again. Allow 20 minutes.

```bash
# 1. In the browser: Settings → Unarchive.
# 2. Stop automation before anything merges.
scripts/retire-repo.sh ably/example --apply --until-readme
# 3. Merge the README pull request.
# 4. Close everything, fix the About box, archive.
scripts/retire-repo.sh ably/example --apply --comments closing-comments/ \
  --description "Archived: moved to apps/example in ably/website" \
  --homepage https://ably.com/docs
```

## The script

[`scripts/retire-repo.sh`](../scripts/retire-repo.sh) needs `gh` (signed in, with admin on the repository) and `jq`.
It changes nothing unless you pass `--apply`, so run it without first to see what it will do.

- It refuses to change an archived repository, and says how to unarchive it.
- It won't archive while any human pull request or issue lacks a closing comment, or while the README doesn't mention the archive.
- Running it twice is safe: it only acts on what is still open or still on.

Closing comments live in a directory you pass with `--comments`:

| File | Used for |
| ---- | -------- |
| `pr.md` | Every pull request not from a bot. |
| `issue.md` | Every issue. |
| `pr-123.md`, `issue-45.md` | That one item, instead of the default. |

`{author}` in a comment becomes the author's `@login`.
Add `<!-- reason: completed -->` to an issue comment to close it as completed rather than not planned.
Add `<!-- keep open -->` to an item's own file to leave that item open on purpose, for example until the work its comment will point to exists.
The script reports it and still archives, so closing it later means unarchiving again.

## Standard texts

Fill in the angle brackets.

### README banner

```markdown
# <Name> (archive)

> [!IMPORTANT]
> This repository is archived and read-only. Its source moved to <new home> in <month year>.
> <What readers should use instead, with a link.>

## Report a problem

<The public route: an issue tracker, a feedback form, or https://ably.com/support.>

Pull requests and new issues are no longer accepted here.
```

### Pull request comment

```markdown
This repository is archived, so this pull request can't merge here. The code now lives in <new home>.

{author}, if the change is still wanted, please open it there. If you don't work at Ably, <public route>. Thank you for contributing.
```

### Issue comment

```markdown
This repository is archived, so its issues are being closed. <The answer, or where this is now tracked.>

If this still affects you, <public route>.
```
