#!/usr/bin/env python3
"""Check String Catalog completeness, format placeholders, and App Shortcut tokens."""

from __future__ import annotations

import argparse
import json
import plistlib
import re
import sys
import textwrap
from pathlib import Path
from typing import Any


PLACEHOLDER = re.compile(r"%(?:[0-9]+\$)?(?:lld|ll[diu]|[diuoxXfFeEgGaAcCsSpn@])")
APP_TOKEN = chr(36) + "{applicationName}"
RUNTIME_LITERAL = re.compile(r'(?:AppLocalization|WidgetLocalization)\.(?:string|format)\(\s*"((?:\\.|[^"\\])*)"')
ENUM_DECLARATION = re.compile(r"\benum\s+\w+[^\{]*\{")
ENUM_STRING_CASE = re.compile(r'^\s*case\s+[^\n=]+?\s*=\s*"((?:\\.|[^"\\])*)"', re.MULTILINE)
SWIFT_STRING = re.compile(r'"((?:\\.|[^"\\])*)"')
RAW_CONDITIONAL_TEXT = re.compile(r'\bText\(\s*[^()\n]*?\?\s*"((?:\\.|[^"\\])*)"\s*:\s*"((?:\\.|[^"\\])*)"\s*\)')
CJK_TEXT = re.compile(r"[\u3400-\u4dbf\u4e00-\u9fff]")


def format_signature(value: str) -> list[tuple[int, str]]:
    """Match both positional and implicit arguments, including their types and multiplicity."""
    signature = []
    for index, token in enumerate(PLACEHOLDER.findall(value.replace("%%", "")), 1):
        position, separator, kind = token[1:].partition("$")
        signature.append((int(position), kind) if separator else (index, token[1:]))
    return sorted(signature)


def reject_duplicate_keys(pairs: list[tuple[str, Any]]) -> dict[str, Any]:
    result: dict[str, Any] = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate JSON key: {key!r}")
        result[key] = value
    return result


def read_json(path: Path) -> dict[str, Any]:
    return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=reject_duplicate_keys)


def check_string_catalog(path: Path, *, locale: str, errors: list[str]) -> dict[str, Any]:
    catalog = read_json(path)
    strings = catalog.get("strings", {})
    for key, entry in strings.items():
        if not key:
            continue
        unit = entry.get("localizations", {}).get(locale, {}).get("stringUnit")
        value = unit.get("value") if unit else None
        state = unit.get("state") if unit else None
        if not value or state != "translated":
            errors.append(f"{path}: {key!r} has no translated {locale} string")
            continue
        if locale == "en" and CJK_TEXT.search(value):
            errors.append(f"{path}: untranslated Chinese in {key!r}")
        source = entry.get("localizations", {}).get(catalog["sourceLanguage"], {}).get("stringUnit", {})
        for language, candidate in ((locale, value), (catalog["sourceLanguage"], source.get("value", key))):
            if format_signature(key) != format_signature(candidate):
                errors.append(
                    f"{path}: {language} placeholder mismatch for {key!r}: "
                    f"{format_signature(key)!r} != {format_signature(candidate)!r}"
                )
    return catalog


def enum_blocks(source: str) -> list[str]:
    """Return enum bodies using a small brace scanner, including nested enums."""
    blocks: list[str] = []
    for match in ENUM_DECLARATION.finditer(source):
        opening = source.find("{", match.start(), match.end())
        depth = 1
        cursor = opening + 1
        while cursor < len(source) and depth:
            if source[cursor] == "{":
                depth += 1
            elif source[cursor] == "}":
                depth -= 1
            cursor += 1
        if depth == 0:
            blocks.append(source[opening + 1 : cursor - 1])
    return blocks


def runtime_localization_keys(app_dir: Path) -> set[str]:
    keys: set[str] = set()
    for source_path in app_dir.rglob("*.swift"):
        source = source_path.read_text(encoding="utf-8")
        keys.update(
            match.group(1).replace('\\"', '"').replace("\\n", "\n")
            for match in RUNTIME_LITERAL.finditer(source)
        )
        for body in enum_blocks(source):
            localized_raw_value = "AppLocalization.string(rawValue)" in body
            raw_value_display_name = bool(
                re.search(r"var\s+displayName\s*:\s*String\s*\{[^}]*\brawValue\b", body, re.DOTALL)
            )
            if localized_raw_value or raw_value_display_name:
                keys.update(match.group(1) for match in ENUM_STRING_CASE.finditer(body))
    return keys


def check_runtime_keys(
    source_dir: Path,
    catalog_path: Path,
    catalog: dict[str, Any],
    *,
    locale: str,
    errors: list[str],
) -> None:
    strings = catalog.get("strings", {})
    for key in sorted(runtime_localization_keys(source_dir)):
        unit = strings.get(key, {}).get("localizations", {}).get(locale, {}).get("stringUnit")
        if not unit or unit.get("state") != "translated" or not unit.get("value"):
            errors.append(f"{catalog_path}: runtime key {key!r} has no translated {locale} string")


def check_view_literals(app_dir: Path, catalog: dict[str, Any], *, locale: str, errors: list[str]) -> None:
    """Check static Chinese UI literals outside previews against the active catalog."""
    strings = catalog.get("strings", {})
    # Seed names in the view models are passed indirectly to the localization function.
    # Check the literal arrays as well as compiler-extracted UI keys.
    paths = list((app_dir / "Views").rglob("*.swift"))
    paths.extend((app_dir / "ViewModels").rglob("*.swift"))
    paths.extend((app_dir / "Models").rglob("*.swift"))
    paths.extend((app_dir / "AppIntents").rglob("*.swift"))
    for relative in ("Utilities/DataInitializer.swift", "Utilities/CategoryIconConfig.swift",
                     "Services/SmartRecommendationService.swift", "Services/TestDataGenerator.swift"):
        if (app_dir / relative).exists():
            paths.append(app_dir / relative)
    for source_path in paths:
        source = source_path.read_text(encoding="utf-8").split("#Preview", maxsplit=1)[0]
        for match in SWIFT_STRING.finditer(source):
            key = match.group(1).replace("\\n", "\n").replace('\\"', '"')
            key = textwrap.dedent(key).strip()
            if not CJK_TEXT.search(key) or "\\(" in key or key.startswith("mailto:"):
                continue
            unit = strings.get(key, {}).get("localizations", {}).get(locale, {}).get("stringUnit")
            if not unit or unit.get("state") != "translated" or not unit.get("value"):
                line = source.count("\n", 0, match.start()) + 1
                errors.append(
                    f"{source_path}:{line}: visible CJK literal {key!r} has no translated {locale} catalog entry"
                )


def check_raw_conditional_text(app_dir: Path, *, errors: list[str]) -> None:
    """Reject Text(String) ternaries, which bypass SwiftUI's localized literal initializer."""
    for source_path in (app_dir / "Views").rglob("*.swift"):
        source = source_path.read_text(encoding="utf-8").split("#Preview", maxsplit=1)[0]
        for match in RAW_CONDITIONAL_TEXT.finditer(source):
            if not any(CJK_TEXT.search(match.group(index)) for index in (1, 2)):
                continue
            line = source.count("\n", 0, match.start()) + 1
            errors.append(
                f"{source_path}:{line}: conditional Text(String) bypasses String Catalog lookup"
            )


def check_shortcuts(path: Path, *, locale: str, errors: list[str]) -> dict[str, Any]:
    catalog = read_json(path)
    for key, entry in catalog.get("strings", {}).items():
        source_sets = entry.get("localizations", {}).get("zh-Hans", {}).get("stringSet", {}).get("values", [])
        localized = entry.get("localizations", {}).get(locale, {}).get("stringSet", {})
        values = localized.get("values", [])
        if localized.get("state") != "translated" or not values:
            errors.append(f"{path}: {key!r} has no translated {locale} phrases")
            continue
        if any(phrase.count(APP_TOKEN) != 1 for phrase in source_sets + values):
            errors.append(f"{path}: each phrase for {key!r} must have one application-name token")
        if key.count(APP_TOKEN) != 1:
            errors.append(f"{path}: unexpected source token count for {key!r}")
        if not source_sets:
            errors.append(f"{path}: {key!r} has no Simplified Chinese phrase set")
    return catalog


def check_compiler_keys(
    directory: Path, target: str, catalog: dict[str, Any], *, errors: list[str]
) -> None:
    """Compare actual Swift extraction with shipped strings. Ignore preview-only lines."""
    extracted = list((directory / f"{target}.build" / "Objects-normal").rglob("*.stringsdata"))
    if not extracted:
        errors.append(f"No Xcode stringsdata for {target} in {directory}")
        return
    checked: set[str] = set()
    for path in extracted:
        data = read_json(path)
        if not data.get("tables", {}).get("Localizable"):
            continue
        source = Path(data["source"])
        if not source.is_file():
            errors.append(f"Missing source for {path.name}, rebuild the target.")
            continue
        content = source.read_text(encoding="utf-8")
        preview = content.find("#Preview")
        last_line = content.count("\n", 0, preview) + 1 if preview != -1 else None
        for entry in data.get("tables", {}).get("Localizable", []):
            # Release builds can emit App Intent parameters without source coordinates.
            # Keep those keys in the check. Only known preview locations are excluded.
            line = entry.get("location", {}).get("startingLine")
            if last_line and line is not None and line >= last_line:
                continue
            key = entry["key"]
            checked.add(key)
            if key and key not in catalog["strings"]:
                errors.append(f"{source.name}:{line or '?'}: missing Xcode key {key!r}")
    if not checked:
        errors.append(f"Empty compiler extraction for {target}")
    print(f"Checked {len(checked)} compiler keys for {target} outside previews.")


def check_app_bundle(
    root: Path,
    app_catalog: dict[str, Any],
    widget_catalog: dict[str, Any],
    app_info: dict[str, Any],
    widget_info: dict[str, Any],
    shortcuts: dict[str, Any],
    *,
    errors: list[str],
) -> None:
    """Read actual Xcode products, including fallback values outside the .lproj files."""
    def read_plist(path: Path) -> dict[str, Any]:
        try:
            return plistlib.loads(path.read_bytes())
        except (OSError, plistlib.InvalidFileException) as exc:
            errors.append(f"Missing or unreadable {path}: {exc}")
            return {}

    for bundle, catalog, metadata in (
        (root, app_catalog, app_info),
        (root / "PlugIns/jizhangWidgetExtension.appex", widget_catalog, widget_info),
    ):
        info = read_plist(bundle / "Info.plist")
        if info.get("CFBundleDevelopmentRegion") != catalog["sourceLanguage"]:
            errors.append(f"{bundle}: development region and catalog source differ")
        required = ["CFBundleDisplayName"]
        if bundle == root:
            required.append("NSSiriUsageDescription")
        for key in required:
            if not info.get(key):
                errors.append(f"{bundle}: missing base {key}")
        for lang in ("zh-Hans", "en"):
            folder = bundle / f"{lang}.lproj"
            compiled_info = read_plist(folder / "InfoPlist.strings")
            for key, entry in metadata["strings"].items():
                expected = entry["localizations"][lang]["stringUnit"]["value"]
                if compiled_info.get(key) != expected:
                    errors.append(f"{folder}: missing or outdated {key}")
            if bundle == root:
                compiled = read_plist(folder / "AppShortcuts.strings")
                phrases = [
                    phrase
                    for entry in shortcuts["strings"].values()
                    for phrase in entry["localizations"][lang]["stringSet"]["values"]
                ]
                if sorted(compiled.values()) != sorted(phrases):
                    errors.append(f"{folder}: compiled App Shortcuts phrases differ from source")
        english = read_plist(bundle / "en.lproj/Localizable.strings")
        # Source-language values equal to the key can be omitted by the compiler.
        source_path = bundle / "zh-Hans.lproj/Localizable.strings"
        chinese = read_plist(source_path) if source_path.is_file() else {}
        for key, entry in catalog["strings"].items():
            if not key:
                continue
            translations = entry.get("localizations", {})
            expected = translations.get("en", {}).get("stringUnit", {}).get("value")
            if english.get(key) != expected:
                errors.append(f"{bundle}: missing or outdated English string {key!r}")
            source = translations.get("zh-Hans", {}).get("stringUnit", {}).get("value", key)
            if chinese.get(key, key) != source:
                errors.append(f"{bundle}: outdated Simplified Chinese string {key!r}")
        print(f"Checked {bundle.name} metadata and {len(english)} compiled English strings.")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--extracted-main", type=Path)
    parser.add_argument("--extracted-widget", type=Path)
    parser.add_argument("--xcode-intermediates", type=Path, help="Xcode jizhang.build/<configuration>-iphonesimulator directory")
    parser.add_argument("--app-bundle", type=Path, help="Compiled jizhang.app including its embedded Widget")
    args = parser.parse_args()

    app_dir = args.root / "jizhang/jizhang"
    widget_dir = args.root / "jizhang/jizhangWidget"
    errors: list[str] = []
    main_catalog = check_string_catalog(app_dir / "Localizable.xcstrings", locale="en", errors=errors)
    check_runtime_keys(
        app_dir, app_dir / "Localizable.xcstrings", main_catalog, locale="en", errors=errors
    )
    check_view_literals(app_dir, main_catalog, locale="en", errors=errors)
    widget_catalog = check_string_catalog(widget_dir / "Localizable.xcstrings", locale="en", errors=errors)
    check_runtime_keys(
        widget_dir, widget_dir / "Localizable.xcstrings", widget_catalog, locale="en", errors=errors
    )
    check_view_literals(widget_dir, widget_catalog, locale="en", errors=errors)
    if args.xcode_intermediates:
        check_compiler_keys(args.xcode_intermediates, "jizhang", main_catalog, errors=errors)
        check_compiler_keys(args.xcode_intermediates, "jizhangWidgetExtension", widget_catalog, errors=errors)
    check_raw_conditional_text(app_dir, errors=errors)
    shortcuts = check_shortcuts(app_dir / "AppShortcuts.xcstrings", locale="en", errors=errors)

    app_info = read_json(app_dir / "InfoPlist.xcstrings")
    for key in ("CFBundleDisplayName", "NSSiriUsageDescription", "CFBundleTypeName", "UTTypeDescription"):
        unit = app_info.get("strings", {}).get(key, {}).get("localizations", {}).get("en", {}).get("stringUnit")
        if not unit or unit.get("state") != "translated" or not unit.get("value"):
            errors.append(f"{app_dir / 'InfoPlist.xcstrings'}: missing translated en value for {key}")

    widget_info = read_json(widget_dir / "InfoPlist.xcstrings")
    unit = widget_info.get("strings", {}).get("CFBundleDisplayName", {}).get("localizations", {}).get("en", {}).get("stringUnit")
    if not unit or unit.get("state") != "translated" or not unit.get("value"):
        errors.append(f"{widget_dir / 'InfoPlist.xcstrings'}: missing translated en widget name")

    if args.app_bundle:
        check_app_bundle(args.app_bundle, main_catalog, widget_catalog, app_info, widget_info, shortcuts, errors=errors)

    for extracted_path, active_catalog, label in (
        (args.extracted_main, main_catalog, "main app"),
        (args.extracted_widget, widget_catalog, "widget"),
    ):
        if extracted_path:
            extracted = read_json(extracted_path)
            missing = sorted(set(extracted.get("strings", {})) - set(active_catalog.get("strings", {})))
            if missing:
                errors.append(f"{label}: {len(missing)} extracted source keys are absent from the active catalog: {missing[:20]}")

    print(
        f"Main {len(main_catalog.get('strings', {}))} keys, "
        f"widget {len(widget_catalog.get('strings', {}))} keys."
    )
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    print("English app and widget catalogs, runtime and view strings, placeholders, metadata, and shortcut tokens passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
