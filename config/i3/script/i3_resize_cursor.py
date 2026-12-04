#!/usr/bin/env python3
"""Replace already loaded, named X11 cursors with another Xcursor size."""

import configparser
import ctypes
import hashlib
import os
import struct
import sys
from pathlib import Path


def cursor_paths() -> list[Path]:
    configured = os.environ.get("XCURSOR_PATH")
    if configured:
        return [Path(part).expanduser() for part in configured.split(":") if part]
    return [
        Path.home() / ".icons",
        Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "icons",
        Path("/usr/local/share/icons"),
        Path("/usr/share/icons"),
        Path("/usr/share/pixmaps"),
    ]


def cursor_names(theme: str) -> set[str]:
    names = set()
    visited = set()
    pending = [theme, "default"]
    paths = cursor_paths()
    while pending:
        current = pending.pop()
        if current in visited:
            continue
        visited.add(current)
        for base in paths:
            theme_dir = base / current
            cursor_dir = theme_dir / "cursors"
            if cursor_dir.is_dir():
                names.update(entry.name for entry in cursor_dir.iterdir() if entry.is_file())
            index = theme_dir / "index.theme"
            if index.is_file():
                config = configparser.ConfigParser(interpolation=None)
                try:
                    config.read(index)
                    inherited = config.get("Icon Theme", "Inherits", fallback="")
                except configparser.Error:
                    inherited = ""
                pending.extend(name.strip() for name in inherited.split(",") if name.strip())
    return names


def available_sizes(cursor_file: Path) -> list[int]:
    data = cursor_file.read_bytes()
    if len(data) < 16 or data[:4] != b"Xcur":
        raise ValueError(f"Not an Xcursor file: {cursor_file}")
    table_count = struct.unpack_from("<I", data, 12)[0]
    if 16 + table_count * 12 > len(data):
        raise ValueError(f"Invalid Xcursor table: {cursor_file}")
    sizes = set()
    for index in range(table_count):
        chunk_type, nominal_size, _position = struct.unpack_from("<III", data, 16 + index * 12)
        if chunk_type == 0xFFFD0002 and 16 <= nominal_size <= 128:
            sizes.add(nominal_size)
    return sorted(sizes)


def find_cursor_file(theme: str, name: str) -> Path | None:
    # Like libXcursor: the theme and what it inherits, then the "default" theme.
    # Some themes are icon-only (Adwaita on Ubuntu 22.04 has no cursors), yet X
    # still shows the cursors of "default" for them.
    visited = set()
    for start in (theme, "default"):
        pending = [start]
        while pending:
            current = pending.pop(0)
            if current in visited:
                continue
            visited.add(current)
            for base in cursor_paths():
                theme_dir = base / current
                candidate = theme_dir / "cursors" / name
                if candidate.is_file():
                    return candidate
                index = theme_dir / "index.theme"
                if index.is_file():
                    config = configparser.ConfigParser(interpolation=None)
                    try:
                        config.read(index)
                        inherited = config.get("Icon Theme", "Inherits", fallback="")
                    except configparser.Error:
                        inherited = ""
                    pending.extend(item.strip() for item in inherited.split(",") if item.strip())
    return None


def base_theme(theme: str) -> str:
    for base in cursor_paths():
        index = base / theme / "index.theme"
        if index.is_file():
            config = configparser.ConfigParser(interpolation=None)
            try:
                config.read(index)
                original = config.get("Icon Theme", "X-I3-BaseTheme", fallback="")
            except configparser.Error:
                original = ""
            if original:
                return original
    return theme


def scaled_cursor_file(source: Path, size: int) -> bytes:
    data = source.read_bytes()
    if len(data) < 16 or data[:4] != b"Xcur":
        raise ValueError(f"Not an Xcursor file: {source}")
    count = struct.unpack_from("<I", data, 12)[0]
    if 16 + count * 12 > len(data):
        raise ValueError(f"Invalid Xcursor table: {source}")
    entries = []
    for index in range(count):
        chunk_type, nominal, position = struct.unpack_from("<III", data, 16 + index * 12)
        if chunk_type != 0xFFFD0002 or position + 36 > len(data):
            continue
        header_size, _, _, _, width, height, xhot, yhot, delay = struct.unpack_from(
            "<IIIIIIIII", data, position
        )
        if width == 0 or height == 0 or position + header_size + width * height * 4 > len(data):
            continue
        entries.append((nominal, position + header_size, width, height, xhot, yhot, delay))
    if not entries:
        raise ValueError(f"No cursor images in {source}")
    source_size = min({entry[0] for entry in entries}, key=lambda value: (abs(value - size), -value))
    frames = []
    for nominal, pixels_start, width, height, xhot, yhot, delay in entries:
        if nominal != source_size:
            continue
        new_width = max(1, round(width * size / source_size))
        new_height = max(1, round(height * size / source_size))
        pixels = data[pixels_start : pixels_start + width * height * 4]
        scaled = bytearray(new_width * new_height * 4)
        for row in range(new_height):
            source_row = min(height - 1, (row * height) // new_height)
            for column in range(new_width):
                source_column = min(width - 1, (column * width) // new_width)
                destination = (row * new_width + column) * 4
                origin = (source_row * width + source_column) * 4
                scaled[destination : destination + 4] = pixels[origin : origin + 4]
        new_xhot = min(new_width - 1, round(xhot * size / source_size))
        new_yhot = min(new_height - 1, round(yhot * size / source_size))
        frames.append(
            struct.pack(
                "<IIIIIIIII", 36, 0xFFFD0002, size, 1,
                new_width, new_height, new_xhot, new_yhot, delay,
            ) + scaled
        )
    output = bytearray(struct.pack("<4sIII", b"Xcur", 16, 0x10000, len(frames)))
    position = 16 + 12 * len(frames)
    for frame in frames:
        output.extend(struct.pack("<III", 0xFFFD0002, size, position))
        position += len(frame)
    for frame in frames:
        output.extend(frame)
    return bytes(output)


def ensure_theme(theme: str, size: int) -> str:
    original = base_theme(theme)
    left_ptr = find_cursor_file(original, "left_ptr")
    if left_ptr is None:
        raise RuntimeError(f"Theme {original!r} has no left_ptr cursor")
    if size in available_sizes(left_ptr):
        return original
    theme_name = f"I3Scaled-{hashlib.sha256(original.encode()).hexdigest()[:8]}-{size}"
    theme_dir = Path.home() / ".icons" / theme_name
    marker = theme_dir / "index.theme"
    if marker.is_file():
        return theme_name
    cursors_dir = theme_dir / "cursors"
    cursors_dir.mkdir(parents=True, exist_ok=True)
    generated = 0
    for name in sorted(cursor_names(original)):
        source = find_cursor_file(original, name)
        if source is None:
            continue
        try:
            (cursors_dir / name).write_bytes(scaled_cursor_file(source, size))
            generated += 1
        except ValueError:
            continue
    if not generated or not (cursors_dir / "left_ptr").is_file():
        raise RuntimeError(f"Could not generate a scaled cursor theme from {original!r}")
    marker.write_text(
        f"[Icon Theme]\nName={theme_name}\nInherits={original}\nX-I3-BaseTheme={original}\n"
    )
    return theme_name


def resize_existing_cursors(size: int, theme: str) -> int:
    x11 = ctypes.CDLL("libX11.so.6")
    xcursor = ctypes.CDLL("libXcursor.so.1")
    xfixes = ctypes.CDLL("libXfixes.so.3")
    display_type = ctypes.c_void_p
    cursor_type = ctypes.c_ulong

    x11.XOpenDisplay.argtypes = [ctypes.c_char_p]
    x11.XOpenDisplay.restype = display_type
    x11.XCloseDisplay.argtypes = [display_type]
    x11.XSync.argtypes = [display_type, ctypes.c_int]
    x11.XFreeCursor.argtypes = [display_type, cursor_type]
    xcursor.XcursorSetDefaultSize.argtypes = [display_type, ctypes.c_int]
    xcursor.XcursorSetDefaultSize.restype = ctypes.c_int
    xcursor.XcursorSetTheme.argtypes = [display_type, ctypes.c_char_p]
    xcursor.XcursorLibraryLoadCursor.argtypes = [display_type, ctypes.c_char_p]
    xcursor.XcursorLibraryLoadCursor.restype = cursor_type
    xfixes.XFixesQueryVersion.argtypes = [
        display_type, ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_int)
    ]
    xfixes.XFixesQueryVersion.restype = ctypes.c_int
    xfixes.XFixesChangeCursorByName.argtypes = [display_type, cursor_type, ctypes.c_char_p]

    display = x11.XOpenDisplay(None)
    if not display:
        raise RuntimeError("Cannot open the X11 display")
    try:
        major = ctypes.c_int(2)
        minor = ctypes.c_int(0)
        if not xfixes.XFixesQueryVersion(display, ctypes.byref(major), ctypes.byref(minor)) or major.value < 2:
            raise RuntimeError("XFixes 2.0 or newer is required for live cursor resizing")
        if not xcursor.XcursorSetDefaultSize(display, size):
            raise RuntimeError("Could not set the Xcursor size")
        xcursor.XcursorSetTheme(display, os.fsencode(theme))
        changed = 0
        for name in sorted(cursor_names(theme)):
            encoded_name = os.fsencode(name)
            cursor = xcursor.XcursorLibraryLoadCursor(display, encoded_name)
            if cursor:
                xfixes.XFixesChangeCursorByName(display, cursor, encoded_name)
                x11.XFreeCursor(display, cursor)
                changed += 1
        x11.XSync(display, 0)
        if not changed:
            raise RuntimeError(f"No cursors were found for theme {theme!r}")
        return changed
    finally:
        x11.XCloseDisplay(display)


if __name__ == "__main__":
    try:
        if len(sys.argv) == 3 and sys.argv[1] == "--base-theme":
            print(base_theme(sys.argv[2]))
            sys.exit(0)
        if len(sys.argv) == 4 and sys.argv[1] == "--ensure-theme":
            print(ensure_theme(sys.argv[2], int(sys.argv[3])))
            sys.exit(0)
        if len(sys.argv) == 3 and sys.argv[1] == "--cursor-file":
            cursor_file = find_cursor_file(sys.argv[2], "left_ptr")
            if cursor_file is None:
                raise RuntimeError(f"No left_ptr cursor for theme {sys.argv[2]!r}")
            print(cursor_file)
            sys.exit(0)
        if len(sys.argv) == 3 and sys.argv[1] == "--sizes":
            print(" ".join(str(size) for size in available_sizes(Path(sys.argv[2]))))
            sys.exit(0)
        if len(sys.argv) != 3:
            raise ValueError(
                "Usage: i3_resize_cursor.py SIZE THEME | --sizes CURSOR_FILE | --cursor-file THEME"
            )
        size_arg = int(sys.argv[1])
        if not 16 <= size_arg <= 128:
            raise ValueError("Cursor size must be between 16 and 128 pixels")
        count = resize_existing_cursors(size_arg, sys.argv[2])
        print(f"Updated {count} named X11 cursor shapes")
    except (OSError, RuntimeError, ValueError) as error:
        print(error, file=sys.stderr)
        sys.exit(1)
