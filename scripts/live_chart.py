"""Capture the MetaTrader terminal chart with the expert's panel on it.

Usage: python scripts/live_chart.py <tag> <seq>
Saves chart_<tag>_<seq>.png and appends to chartlog_<tag>.txt.

Shot 2 brings the terminal to the front, closes Market Watch, the Data Window
and the toolbox, then switches the chart to full screen so the frame is the
chart pane and nothing else. Later shots just capture.
"""
import ctypes
import os
import sys
import time
from ctypes import wintypes

from PIL import Image

u = ctypes.windll.user32
g = ctypes.windll.gdi32

SW_SHOWMAXIMIZED = 3
PW_RENDERFULLCONTENT = 2

tag = sys.argv[1]
seq = sys.argv[2]
logpath = 'chartlog_%s.txt' % tag


def log(msg):
    line = '[%s seq %s] %s' % (time.strftime('%H:%M:%S'), seq, msg)
    print(line, flush=True)
    try:
        with open(logpath, 'a', encoding='utf-8') as f:
            f.write(line + '\n')
    except Exception:
        pass


def find_window():
    found = []
    CB = ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)

    def cb(h, _):
        n = u.GetWindowTextLengthW(h)
        if n:
            b = ctypes.create_unicode_buffer(n + 1)
            u.GetWindowTextW(h, b, n + 1)
            title = b.value.lower()
            if u.IsWindowVisible(h) and 'metatrader 5' in title:
                found.append((h, b.value))
        return True

    u.EnumWindows(CB(cb), 0)
    return found[0] if found else (None, '')


def rect(hwnd):
    r = wintypes.RECT()
    u.GetWindowRect(hwnd, ctypes.byref(r))
    return r.left, r.top, r.right - r.left, r.bottom - r.top


class BMIH(ctypes.Structure):
    _fields_ = [("biSize", wintypes.DWORD), ("biWidth", wintypes.LONG),
                ("biHeight", wintypes.LONG), ("biPlanes", wintypes.WORD),
                ("biBitCount", wintypes.WORD), ("biCompression", wintypes.DWORD),
                ("biSizeImage", wintypes.DWORD), ("biXPelsPerMeter", wintypes.LONG),
                ("biYPelsPerMeter", wintypes.LONG), ("biClrUsed", wintypes.DWORD),
                ("biClrImportant", wintypes.DWORD)]


def capture(hwnd, path):
    l, t, w, h = rect(hwnd)
    hdc = u.GetWindowDC(hwnd)
    mdc = g.CreateCompatibleDC(hdc)
    bmp = g.CreateCompatibleBitmap(hdc, w, h)
    g.SelectObject(mdc, bmp)
    u.PrintWindow(hwnd, mdc, PW_RENDERFULLCONTENT)
    bi = BMIH()
    bi.biSize = ctypes.sizeof(BMIH)
    bi.biWidth = w
    bi.biHeight = -h
    bi.biPlanes = 1
    bi.biBitCount = 32
    bi.biCompression = 0
    buf = ctypes.create_string_buffer(w * h * 4)
    g.GetDIBits(mdc, bmp, 0, h, buf, ctypes.byref(bi), 0)
    g.DeleteObject(bmp)
    g.DeleteDC(mdc)
    u.ReleaseDC(hwnd, hdc)
    Image.frombuffer('RGBA', (w, h), buf, 'raw', 'BGRA', 0, 1).convert('RGB').save(path)
    log('window %dx%d -> %s' % (w, h, path))


hwnd, title = None, ''
deadline = time.time() + 90
while time.time() < deadline and not hwnd:
    hwnd, title = find_window()
    if not hwnd:
        time.sleep(2)
log('terminal window %s "%s"' % (hwnd, title))

if hwnd:
    try:
        if seq == '2':
            u.ShowWindow(hwnd, SW_SHOWMAXIMIZED)
            u.SetForegroundWindow(hwnd)
            time.sleep(1.5)
            log('foreground: %s' % (u.GetForegroundWindow() == hwnd))
            import pyautogui
            pyautogui.FAILSAFE = False
            for combo in (('ctrl', 'm'), ('ctrl', 'd'), ('ctrl', 't')):
                pyautogui.hotkey(*combo)
                time.sleep(1.0)
                log('sent %s' % '+'.join(combo))
            pyautogui.press('f11')
            time.sleep(2.0)
            log('sent f11')
            hwnd2, title2 = find_window()
            if hwnd2:
                hwnd, title = hwnd2, title2
                log('window after f11: "%s"' % title)
    except Exception as e:
        log('ui step failed: %r' % (e,))

    capture(hwnd, 'chart_%s_%s.png' % (tag, seq))
else:
    from PIL import ImageGrab
    ImageGrab.grab().save('chart_%s_%s.png' % (tag, seq))
    log('fallback full-screen shot')
