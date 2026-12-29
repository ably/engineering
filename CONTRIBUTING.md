# Contributing

This repository contains markdown files and is intended to be consumed directly from GitHub's repository browser.

## Agents read these guides

Ably's agent skills fetch the guides in [`best-practices/`](best-practices/) from `main` each time they run, so a merged change reaches coding agents straight away.
A skill that fetches a guide breaks when its file is renamed or removed.
When you move a guide, leave a short file at the old path that links to the new one, as [`features-specification.md`](best-practices/features-specification.md) does, and list the guide in the [index](best-practices/README.md).

## Lint

To check your formatting use:

    npm run lint

If this is the first time you've run that command then you will first need to use:

    npm install

This same Lint command is run in the CI environment by the [Check workflow](.github/workflows/check.yaml).
