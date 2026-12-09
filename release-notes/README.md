# Release notes

Each pull request with a user-facing change adds its own file here, named after its issue or pull request number, eg. `444.md`.
The file has one or more bullets in the style of [CHANGELOG.md](../CHANGELOG.md): backtick function and parameter names, link the issue, and credit an external reporter.

```markdown
- Fix Windows integrated authentication to Certificate Manager, Self-Hosted failing with *(401) Unauthorized*, [#444](https://github.com/Venafi/VenafiPS/issues/444).  Thanks @um-2024 for the detailed report and fix!
```

The release workflow adds the notes to CHANGELOG.md under the new version, in number order, and deletes the files.
Since every change has its own file, pull requests don't conflict over release notes.

Pull requests without a user-facing change, eg. CI, tests, or internal tooling, use the `skip-release-notes` label instead.
