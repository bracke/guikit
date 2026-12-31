# Agent Instructions

## Toolchain and dependencies

This repository requires Alire GNAT 15. The root, tests, and tools crates pin
`gnat_native = "=15.2.1"`.

Do not run plain system `gnat*`, `gnatmake`, `gnatls`, `gnatprove`, or
`gprbuild` in this workspace. Use `alr exec -- ...` for compiler and builder
commands.

The library and tests require sibling checkouts of `../textrender`, `../hostkit`,
`../messages`, `../i18n`, `../humanize`, `../regexp`, `../shaping` (with `../zlib`,
`../cryptolib` and `../project_tools`) and `../a11ykit` (the `a11y` crate).
The tools crate also needs `../project_tools`. Each Alire root maintains its
own pins. Check both the root and test manifests when changing dependencies.

Full project checks require GNATdoc on `PATH`. To install the version used in
Linux CI, run `alr install gnatdoc=25.2.0` once and add the Alire bin directory
to `PATH` (normally `$HOME/.alire/bin` on Linux).

## Validation

Run from the repository root. Build the checker in the tools crate so Alire
resolves its own dependencies.

```sh
alr exec -- gnatls --version
alr build
alr test
(cd tools && alr exec -- gprbuild -P guikit_check_all.gpr)
tools/bin/check_all
```

Use `tools/bin/check_all --fresh` to rerun AUnit even when the previous
successful result is cached. For documentation changes, run
`tools/bin/check_all --only GNATdoc`. It generates `obj/gnatdoc/html/index.html`
and fails on documentation warnings or skipped units.

## Code and tests

- Use Ada 2022, UTF-8 source, three-space indentation and a 120-character
  line limit. Leave Alire-generated configuration files to Alire.
- Keep GuiKit independent of consumer applications. The caller supplies
  domain data, localized wording and application actions. Drawing primitives
  emit commands. Stateful components can also retain focus and hit regions,
  handle input and emit accessibility nodes.
- When adding a library unit or changing its dependencies, check
  `Check_Layering` in `tools/src/check_all.adb`. Give new units a layer
  and keep the allowed dependencies specific to the unit.
- Cover behavior changes with AUnit tests in `tests/tests/src/`. For a bug
  fix, exercise the failing case. Register new `Guikit_Suite` child suites
  in `tests/tests/src/guikit_suite.adb`.

## Documentation

Use leading GNATdoc comments for public and private declarations in library,
test, tool and example specs. Place package descriptions immediately after
`package … is` when a context clause precedes the package.

- Describe parameters with `@param`, function results with `@return` and
  generic formals with `@formal`.
- Use `@field` and `@enum` or individual comments for record components and
  enumeration literals. Document caller-visible exceptions with `@exception`
  and verify their conditions against the implementation.
- Update the relevant README examples when APIs or build steps change.
  For generated specs, update the generator and regenerate the output.
  The Unicode tables come from `tools/src/generate_bidi_tables.adb`.

## Optional performance and rendering checks

Build the validation programs from the repository root. The benchmark runs
headlessly. Compare timings on the same machine and build profile.

```sh
alr exec -- gprbuild -P examples/validation.gpr
obj/validation/guikit_benchmark
```

The rendering and Toggle List smoke checks open GLFW windows and require
a graphical session with Vulkan framebuffer readback.

```sh
obj/validation/render_checks
alr exec -- gprbuild -P examples/toggle_list_demo.gpr
obj/toggle_list_demo/toggle_list_demo --smoke
```

## Ada automation

Use Ada 2022 for automation, including builds, tests, fixture generators,
benchmarks, release checks and CI helpers. Do not create, generate, restore
or run scripts. This includes temporary wrappers and inline interpreter
commands. Use the existing compiled tools and pass arguments directly.
If a tool is missing, implement it in Ada and document how to build and
test it. Keep test inputs as data and use compiled helpers for executable
fixtures.
