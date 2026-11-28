# Contributing

## Build & test

```bash
# Pure geometry (runs on macOS, no simulator needed).
# If xcode-select points at Command Line Tools, select Xcode's toolchain first:
#   export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift test

# iOS build of the UIKit view
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild -scheme WarpEffect -destination 'generic/platform=iOS Simulator' build
```

## Workflow

`main` is protected: direct pushes are rejected for everyone, including the
maintainer. Work on a branch and open a pull request:

```bash
git switch -c feature/my-change
# ... commit ...
git push -u origin feature/my-change
gh pr create
```

## Ground rules

- `WarpGeometry` must stay free of UIKit so it keeps building/testing on macOS.
- UIKit code lives behind `#if canImport(UIKit)` in the `WarpEffect` target.
- Private API (`_UIPortalView`, and `CAFilter`/`CABackdropLayer` for the blur)
  is accessed through `PortalRuntime`/`EdgeFilterRuntime` only, by runtime name
  lookup — never link a private symbol.
- Every private-API use must be gated by `Configuration.usesPrivateAPIs`, so
  the App Store–safe mode keeps working when new effects are added.
- Every new piece of geometry math needs a unit test with a worked example.

## Licensing

New contributions are MIT. They must be original; do not paste code from
unlicensed sources.
