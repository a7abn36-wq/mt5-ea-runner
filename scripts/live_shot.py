"""Screenshot the Strategy Tester visualisation window while the test runs.

Usage: python scripts/live_shot.py <tag> <seq>
Saves live_<tag>_<seq>.png in the working directory.

The window is captured whole with PrintWindow, so the frame is the tester
window and nothing else: no taskbar, no desktop.

UI steps are positioned as fractions of the window rectangle, so the same
script works on a 1024x768 desktop and on a raised one.

Shot 2 restores the pane split, shot 3 closes the Market Watch and Data Window
panes, shot 4 closes the terminal toolbox, shot 5 maximises the chart pane and
shot 6 grows the window for the final frames.
"""
import ctypes
import os
import sys
import time
from ctypes import wintypes

from PIL import Image

u = ctypes.windll.user32
g = ctypes.windll.gdi32

SW_SHOWNORMAL = 1
SWP_SHOWWINDOW = 0x0040
PW_RENDERFULLCONTENT = 2

tag = sys.argv[1]
seq = sys.argv[2]


def find_window():
    found = []
    CB = ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)

    def cb(h, _):
        n = u.GetWindowTextLengthW(h)
        if n:
            b = ctypes.create_unicode_buffer(n + 1)
            u.GetWindowTextW(h, b, n + 1)
            if u.IsWindowVisible(h) and 'strategy tester visualization' in b.value.lower():
                found.append(h)
        return True

    u.EnumWindows(CB(cb), 0)
    return found[0] if found else None


def rect(hwnd):
    r = wintypes.RECT()
    u.GetWindowRect(hwnd, ctypes.byref(r))
    return r.left, r.top, r.right - r.left, r.bottom - r.top


def click(hwnd, fx, fy, double=False):
    import pyautogui
    pyautogui.FAILSAFE = False
    l, t, w, h = rect(hwnd)
    x, y = l + int(fx * w), t + int(fy * h)
    u.SetCursorPos(x, y)
    time.sleep(0.2)
    if double:
        pyautogui.doubleClick(x, y)
    else:
        pyautogui.click(x, y)
    print('click %d,%d (window %dx%d at %d,%d)' % (x, y, w, h, l, t), flush=True)
    time.sleep(0.9)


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
    print('window %dx%d -> %s' % (w, h, path), flush=True)


class WINDOWPLACEMENT(ctypes.Structure):
    _fields_ = [("length", wintypes.UINT), ("flags", wintypes.UINT),
                ("showCmd", wintypes.UINT),
                ("ptMinPosition", wintypes.POINT), ("ptMaxPosition", wintypes.POINT),
                ("rcNormalPosition", wintypes.RECT)]


def grow(hwnd, want_w=1600, want_h=1000):
    l, t, w, h = rect(hwnd)
    if w >= 1500:
        print('window already %dx%d, leaving it' % (w, h), flush=True)
        return
    try:
        wp = WINDOWPLACEMENT()
        wp.length = ctypes.sizeof(WINDOWPLACEMENT)
        u.GetWindowPlacement(hwnd, ctypes.byref(wp))
        wp.showCmd = SW_SHOWNORMAL
        wp.rcNormalPosition = wintypes.RECT(0, 0, want_w, want_h)
        ok = u.SetWindowPlacement(hwnd, ctypes.byref(wp))
        print('SetWindowPlacement %s' % ok, flush=True)
    except Exception as e:
        print('placement failed', e, flush=True)
    time.sleep(1)
    l, t, w, h = rect(hwnd)
    if w < want_w - 40:
        u.MoveWindow(hwnd, 0, 0, want_w, want_h, True)
        time.sleep(1)
        print('MoveWindow done', flush=True)
    print('window after grow: %dx%d' % rect(hwnd)[2:], flush=True)


hwnd = None
if os.environ.get('VISUAL') == '1':
    deadline = time.time() + 90
    while time.time() < deadline and not hwnd:
        hwnd = find_window()
        if not hwnd:
            time.sleep(2)
    print('visualisation window:', hwnd, flush=True)

if hwnd and os.environ.get('VISUAL') == '1':
    try:
        if seq == '2':
            click(hwnd, 0.23, 0.437, double=True)
            print('restored the pane split', flush=True)
        elif seq == '3':
            click(hwnd, 0.244, 0.107)
            click(hwnd, 0.972, 0.107)
            print('closed the side panes', flush=True)
        elif seq == '4':
            click(hwnd, 0.010, 0.470)
            print('closed the toolbox', flush=True)
        elif seq == '5':
            click(hwnd, 0.297, 0.110, double=True)
            print('maximised the chart pane', flush=True)
        elif seq == '6':
            grow(hwnd)
    except Exception as e:
        print('ui step failed', e, flush=True)

if hwnd:
    capture(hwnd, 'live_%s_%s.png' % (tag, seq))
else:
    from PIL import ImageGrab
    ImageGrab.grab().save('live_%s_%s.png' % (tag, seq))
    print('fallback full-screen shot', flush=True)
