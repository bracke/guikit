# CLAUDE.md

@AGENTS.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

`guikit` is an app-independent, immediate-mode GUI toolkit for Ada 2022, backed by Vulkan + GLFW (`df_vulkan`, `openglada_glfw`) with text rasterization via `textrender`. It was extracted from the `files` desktop file manager; its consumers include the sibling `../files` (file manager), `../launcher` (app launcher), `../archive`, `../search` and `../editor` crates. See `README.md` for the package tour.

## Build & test

Built with Alire (`alr`), which wraps GNAT and the `.gpr` files.
Use Alire GNAT 15 only. The root, tests, and tools crates pin
`gnat_native = "=15.2.1"`. Validate with `alr exec -- gnatls --version`.
Do not run plain system `gnat*`, `gnatmake`, `gnatls`, `gnatprove`, or
`gprbuild` in this workspace.

- `alr build` — compile the library (`libGuikit.a`). Style is checked at compile time, so a clean build passes style.
- `alr test` — run the AUnit suite. It lives in `tests/` as its **own crate** (`tests/alire.toml`, `tests/guikit_tests.gpr`, sources under `tests/tests/src/`), depending on `guikit` + `aunit`. Add a test by writing a `Guikit_Suite.*` child and registering it in `guikit_suite.adb`.
- `alr exec -- gprbuild -P tools/guikit_check_all.gpr && tools/bin/check_all` — run the repository checks.

## The one rule that matters: caller owns policy

Widgets and layout are **domain-free and policy-free**. A `Guikit.Widgets` procedure takes the draw-command vectors `in out` (`Rectangles`, `Text`), plus clip size, geometry, state (active, pressed, enabled, warning) and **already-fitted** text — and only appends rectangles/glyphs. The **caller** keeps everything else: its wording, text fitting/truncation, hit regions, and accessibility nodes. The **look** is guikit's alone: an element's colours, paddings and own sizes (`Layout.Scrollbar_Width`, `Caret_Width`, `Field_Padding`, `List_Padding`, `Button_Height`) are decided here, never taken as parameters; only a colour that is data is passed (a list row's severity, a label, an icon). Never pull application concerns (catalogue wording, file-domain types, hit-testing policy) into guikit. The shared *rules* of localization are generic and live here, apart from the drawing: `Guikit.Locales` (which locale), `Guikit.Localization` (catalogue lookup and fallback, configured by the app with its own catalogue paths), `Guikit.Display_Text` (numbers, sizes, dates) and `Guikit.Sort_Keys`. No widget or layout unit names them — a widget still takes already-localized text. When unsure whether something belongs here, it belongs in the consumer unless it is genuinely generic to any GUI app.

Corollary: guikit must **never** depend on a consumer. No `with Files.*` / `with Launcher.*`, ever. Dependencies point one way (consumer → guikit).

## Dependencies

`alire.toml` pins `textrender`, `hostkit`, `messages`, `i18n`, `humanize` and `a11y` (repository `../a11ykit`) to sibling checkouts (`../<crate>`, not published crates); `df_vulkan` / `openglada_glfw` resolve from the Alire index. Builds fail unless those siblings exist. Alire takes pins from the root crate alone, so every application that builds guikit pins the same siblings in its own `alire.toml`.

## Code style (enforced by the compiler)

From `guikit.gpr` / the Alire config, and failing the build if violated: Ada 2022 (`-gnat2022`, `-gnatX`), 120-character max line (`-gnatyM120`), UTF-8 source (`-gnatW8`), unused-entity warnings (`-gnatwU`). Match the existing code: **3-space indentation**, and **GNATdoc `@param`/`@return` comments before every new public declaration** (see any `.ads`). `config/` is Alire-generated — do not hand-edit it.
