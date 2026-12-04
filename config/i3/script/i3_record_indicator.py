#!/usr/bin/env python3
"""Show a draggable recording timer and click-through capture outline on X11."""

import ctypes
import os
import sys
import time
import tkinter as tk
from pathlib import Path


def process_alive(path: Path) -> bool:
    try:
        pid_text, expected_tick = path.read_text().split()
        stat = Path(f"/proc/{int(pid_text)}/stat").read_text()
        fields = stat[stat.rfind(") ") + 2 :].split()
        return fields[0] != "Z" and fields[19] == expected_tick
    except (OSError, ValueError, IndexError):
        return False


def make_click_through(windows: list[tk.Toplevel]) -> None:
    """Give the outline windows empty XShape input regions."""
    x11 = ctypes.CDLL("libX11.so.6")
    xext = ctypes.CDLL("libXext.so.6")
    x11.XOpenDisplay.argtypes = [ctypes.c_char_p]
    x11.XOpenDisplay.restype = ctypes.c_void_p
    x11.XCloseDisplay.argtypes = [ctypes.c_void_p]
    x11.XSync.argtypes = [ctypes.c_void_p, ctypes.c_int]
    xext.XShapeQueryExtension.argtypes = [
        ctypes.c_void_p, ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_int)
    ]
    xext.XShapeQueryExtension.restype = ctypes.c_int
    xext.XShapeCombineRectangles.argtypes = [
        ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_int,
        ctypes.c_int, ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int,
    ]
    display = x11.XOpenDisplay(None)
    if not display:
        raise RuntimeError("Could not open the X11 display for the recording outline")
    try:
        event_base = ctypes.c_int()
        error_base = ctypes.c_int()
        if not xext.XShapeQueryExtension(display, ctypes.byref(event_base), ctypes.byref(error_base)):
            raise RuntimeError("The X11 Shape extension is required for the recording outline")
        for window in windows:
            # ShapeInput=2, ShapeSet=0, Unsorted=0; zero rectangles means no mouse input.
            xext.XShapeCombineRectangles(display, window.winfo_id(), 2, 0, 0, None, 0, 0, 0)
        x11.XSync(display, 0)
    finally:
        x11.XCloseDisplay(display)


def main() -> None:
    x, y, width, height = (int(value) for value in sys.argv[1:5])
    capture_x, capture_y, capture_width, capture_height = (
        int(value) for value in sys.argv[5:9]
    )
    started_file = Path(sys.argv[9])
    process_file = Path(sys.argv[10])
    ready_file = Path(sys.argv[11])

    root = tk.Tk(className="I3RecordIndicator")
    root.overrideredirect(True)
    root.attributes("-topmost", True)
    root.geometry(f"{width}x{height}+{x}+{y}")
    root.configure(bg="#700000")

    frame = tk.Frame(root, bg="#a40018", highlightbackground="#ff5050", highlightthickness=2)
    frame.pack(fill="both", expand=True)
    label = tk.Label(
        frame,
        text="● READY 00:00:00",
        font=("DejaVu Sans Mono", 11, "bold"),
        fg="white",
        bg="#a40018",
        padx=4,
        pady=0,
    )
    label.pack(fill="both", expand=True)

    drag_offset = None

    def begin_drag(event: tk.Event) -> None:
        nonlocal drag_offset
        drag_offset = (event.x_root - root.winfo_x(), event.y_root - root.winfo_y())

    def drag(event: tk.Event) -> None:
        if drag_offset is None:
            return
        new_x = max(0, event.x_root - drag_offset[0])
        new_y = max(0, event.y_root - drag_offset[1])
        root.geometry(f"+{new_x}+{new_y}")

    def end_drag(_event: tk.Event) -> None:
        nonlocal drag_offset
        drag_offset = None

    for widget in (frame, label):
        widget.bind("<ButtonPress-1>", begin_drag)
        widget.bind("<B1-Motion>", drag)
        widget.bind("<ButtonRelease-1>", end_drag)

    border = min(3, capture_width // 2, capture_height // 2)
    edges = (
        (capture_x, capture_y, capture_width, border),
        (capture_x, capture_y + capture_height - border, capture_width, border),
        (capture_x, capture_y + border, border, capture_height - 2 * border),
        (capture_x + capture_width - border, capture_y + border, border, capture_height - 2 * border),
    )
    outline_windows = []
    for edge_x, edge_y, edge_width, edge_height in edges:
        if edge_width <= 0 or edge_height <= 0:
            continue
        edge = tk.Toplevel(root, class_="I3RecordOutline")
        edge.overrideredirect(True)
        edge.attributes("-topmost", True)
        edge.configure(bg="#f01832")
        edge.geometry(f"{edge_width}x{edge_height}+{edge_x}+{edge_y}")
        outline_windows.append(edge)

    root.update_idletasks()
    root.update()
    make_click_through(outline_windows)
    root.lift()
    for edge in outline_windows:
        edge.lift()
    root.update()
    bounds = (
        root.winfo_rootx(),
        root.winfo_rooty(),
        root.winfo_width(),
        root.winfo_height(),
    )
    temporary_ready = ready_file.with_name(ready_file.name + ".tmp")
    temporary_ready.write_text(" ".join(str(value) for value in bounds) + "\n")
    os.replace(temporary_ready, ready_file)

    def refresh() -> None:
        try:
            started = int(started_file.read_text().strip())
        except (OSError, ValueError):
            label.configure(text="● READY 00:00:00")
        else:
            if not process_alive(process_file):
                root.destroy()
                return
            elapsed = max(0, int(time.time()) - started)
            hours, remainder = divmod(elapsed, 3600)
            minutes, seconds = divmod(remainder, 60)
            label.configure(text=f"● REC {hours:02d}:{minutes:02d}:{seconds:02d}")
        root.after(250, refresh)

    refresh()
    root.mainloop()


if __name__ == "__main__":
    main()
