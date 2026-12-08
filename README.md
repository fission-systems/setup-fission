# Setup Fission Decompiler

[![test](https://github.com/fission-systems/setup-fission/actions/workflows/test.yml/badge.svg)](https://github.com/fission-systems/setup-fission/actions/workflows/test.yml)

A GitHub Action that installs [Fission](https://github.com/fission-systems/Fission), a decompiler CLI for agents and scripts, on a GitHub-hosted runner. It downloads the release archive for the runner, checks it against the SHA-256 that the release publishes, and puts `fission_cli` on `PATH`.

Fission turns ELF, PE and Mach-O binaries into C. Every command can answer with a versioned JSON envelope (`--contract v1 --json`), so a workflow can decompile, search or check a build without screen-scraping.

## Usage

```yaml
- uses: fission-systems/setup-fission@v1
- run: fission_cli --contract v1 info build/app --json
```

Pin a release:

```yaml
- uses: fission-systems/setup-fission@v1
  with:
    version: v0.8.0
```

### Decompile a build and keep the C as an artifact

```yaml
jobs:
  decompile:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - run: make            # produces build/app
      - uses: fission-systems/setup-fission@v1
      - run: fission_cli decomp build/app --all -o decompiled.c
      - uses: actions/upload-artifact@v4
        with:
          name: decompiled
          path: decompiled.c
```

### Check a function against its machine code

`fission_cli verify` runs the decompiled C and the machine code side by side in Fission's emulator and reports whether they agree, with the number of runs it could check:

```yaml
      - run: |
          fission_cli --contract v1 verify build/app --addr 0x401130 --tier ground-truth --json > verify.json
          jq '.data' verify.json
```

A longer walkthrough is on the blog: [Headless decompilation in a script or a CI job](https://fission-systems.dev/blog/headless-decompilation-in-ci.html).

## Inputs

| Input | Default | Description |
|---|---|---|
| `version` | `latest` | Release tag to install, for example `v0.8.0`, or `latest`. |
| `token` | `${{ github.token }}` | Used only to resolve `latest` through the GitHub API, to avoid anonymous rate limits. |

## Outputs

| Output | Description |
|---|---|
| `version` | The release tag that was installed. |
| `path` | The directory that holds `fission_cli`. |

## Runners

| Runner | Release build |
|---|---|
| Linux x64, Linux ARM64 | `x86_64-unknown-linux-gnu`, `aarch64-unknown-linux-gnu` |
| macOS ARM64, macOS x64 | `aarch64-apple-darwin`, `x86_64-apple-darwin` |
| Windows x64 | `x86_64-pc-windows-msvc` (needs the VC++ runtime, which GitHub's Windows images include) |

Any other OS or architecture fails the step with a message, rather than installing something that cannot run.

## What it does not do

It does not install Fission's optional FID signature packs. Run `fission-install-resources` from the same `bin` directory if a workflow needs them.

## License

Apache-2.0, like Fission.
