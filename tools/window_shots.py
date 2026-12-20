#!/usr/bin/env python3
"""Save pictures of the Roblox Studio test windows while a test runs.

Used by `python tools/studio_test.py <suite> --shots`. Only windows that
belong to Studio processes started *after* this helper began are captured
(so a Studio you already had open is never photographed), and each window is
captured on its own with the Windows PrintWindow call, so nothing else on the
desktop ends up in a picture. Pictures go to build/shots/. Windows only,
standard library only.
"""

from __future__ import annotations

import csv
import ctypes
import io
import struct
import subprocess
import threading
import time
import zlib
from ctypes import wintypes
from pathlib import Path

IMAGE_NAME = "RobloxStudioBeta.exe"
PW_RENDERFULLCONTENT = 2


def studio_pids() -> set[int]:
    try:
        text = subprocess.run(
            ["tasklist", "/FI", f"IMAGENAME eq {IMAGE_NAME}", "/FO", "CSV", "/NH"],
            capture_output=True, text=True, timeout=20,
        ).stdout
    except (OSError, subprocess.SubprocessError):
        return set()
    pids = set()
    for row in csv.reader(io.StringIO(text)):
        if len(row) > 1 and row[0].lower() == IMAGE_NAME.lower() and row[1].isdigit():
            pids.add(int(row[1]))
    return pids


class BITMAPINFOHEADER(ctypes.Structure):
    _fields_ = [
        ("biSize", wintypes.DWORD), ("biWidth", wintypes.LONG), ("biHeight", wintypes.LONG),
        ("biPlanes", wintypes.WORD), ("biBitCount", wintypes.WORD), ("biCompression", wintypes.DWORD),
        ("biSizeImage", wintypes.DWORD), ("biXPelsPerMeter", wintypes.LONG), ("biYPelsPerMeter", wintypes.LONG),
        ("biClrUsed", wintypes.DWORD), ("biClrImportant", wintypes.DWORD),
    ]


def _windows_of(pids: set[int]) -> list[int]:
    user32 = ctypes.windll.user32
    found: list[int] = []

    @ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
    def visit(hwnd, _):
        if user32.IsWindowVisible(hwnd):
            pid = wintypes.DWORD()
            user32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
            if pid.value in pids:
                found.append(hwnd)
        return True

    user32.EnumWindows(visit, 0)
    return found


def _capture(hwnd: int) -> tuple[int, int, bytes] | None:
    user32, gdi32 = ctypes.windll.user32, ctypes.windll.gdi32
    for fn in (user32.GetDC, gdi32.CreateCompatibleDC, gdi32.CreateCompatibleBitmap, gdi32.SelectObject):
        fn.restype = ctypes.c_void_p
    rect = wintypes.RECT()
    user32.GetClientRect(wintypes.HWND(hwnd), ctypes.byref(rect))
    width, height = rect.right - rect.left, rect.bottom - rect.top
    if width < 500 or height < 350:
        return None
    window_dc = user32.GetDC(wintypes.HWND(hwnd))
    memory_dc = gdi32.CreateCompatibleDC(ctypes.c_void_p(window_dc))
    bitmap = gdi32.CreateCompatibleBitmap(ctypes.c_void_p(window_dc), width, height)
    old = gdi32.SelectObject(ctypes.c_void_p(memory_dc), ctypes.c_void_p(bitmap))
    try:
        # 1 = client area only, 2 = include GPU-rendered content
        if not user32.PrintWindow(wintypes.HWND(hwnd), ctypes.c_void_p(memory_dc), 1 | PW_RENDERFULLCONTENT):
            return None
        header = BITMAPINFOHEADER()
        header.biSize = ctypes.sizeof(BITMAPINFOHEADER)
        header.biWidth, header.biHeight = width, -height  # top-down
        header.biPlanes, header.biBitCount = 1, 32
        buffer = ctypes.create_string_buffer(width * height * 4)
        gdi32.GetDIBits(ctypes.c_void_p(memory_dc), ctypes.c_void_p(bitmap), 0, height, buffer, ctypes.byref(header), 0)
        return width, height, buffer.raw
    finally:
        gdi32.SelectObject(ctypes.c_void_p(memory_dc), ctypes.c_void_p(old))
        gdi32.DeleteObject(ctypes.c_void_p(bitmap))
        gdi32.DeleteDC(ctypes.c_void_p(memory_dc))
        user32.ReleaseDC(wintypes.HWND(hwnd), ctypes.c_void_p(window_dc))


def _write_png(path: Path, width: int, height: int, bgra: bytes) -> bool:
    rgb = bytearray(width * height * 3)
    rgb[0::3], rgb[1::3], rgb[2::3] = bgra[2::4], bgra[1::4], bgra[0::4]
    if not any(rgb[:: max(1, len(rgb) // 4000)]):
        return False  # all black: the window had nothing drawn yet
    stride = width * 3
    rows = b"".join(b"\x00" + bytes(rgb[y * stride:(y + 1) * stride]) for y in range(height))

    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(rows, 3 if width > 1600 else 6)) + chunk(b"IEND", b"")
    path.write_bytes(png)
    return True


class Shooter:
    """Background thread that photographs new Studio windows every few seconds."""

    def __init__(self, folder: Path, prefix: str, every: float = 4.0, big: tuple[int, int] | None = None):
        self.folder, self.prefix, self.every = folder, prefix, every
        self.big = big          # make each test window this large first (for pictures that will be published)
        self._sized: set[int] = set()
        self.before = studio_pids()
        self.count = 0
        self._stop = threading.Event()
        self._thread = threading.Thread(target=self._loop, daemon=True)

    def start(self) -> "Shooter":
        self.folder.mkdir(parents=True, exist_ok=True)
        for old in self.folder.glob(f"{self.prefix}-*.png"):
            old.unlink()
        self._started = time.time()
        self._thread.start()
        return self

    def stop(self) -> int:
        self._stop.set()
        self._thread.join(timeout=10)
        return self.count

    def _loop(self) -> None:
        while not self._stop.wait(self.every):
            try:
                mine = studio_pids() - self.before
                for index, hwnd in enumerate(sorted(_windows_of(mine))):
                    if self.big and hwnd not in self._sized:
                        self._sized.add(hwnd)
                        user32 = ctypes.windll.user32
                        user32.ShowWindow(wintypes.HWND(hwnd), 9)  # restore if maximised
                        # no move to the front, no stealing of the keyboard
                        user32.SetWindowPos(wintypes.HWND(hwnd), None, 40, 20, self.big[0], self.big[1], 0x0004 | 0x0010)
                        continue  # photographed from the next round on, once it has redrawn
                    shot = _capture(hwnd)
                    if shot:
                        seconds = int(time.time() - self._started)
                        path = self.folder / f"{self.prefix}-{seconds:04d}s-w{index}.png"
                        if _write_png(path, *shot):
                            self.count += 1
            except Exception as error:  # pictures are a nicety; never break a test run
                print(f"[shots] skipped a picture: {error}")
