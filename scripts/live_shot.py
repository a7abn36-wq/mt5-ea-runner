"""Screenshot the Strategy Tester visualisation window while the test runs.

Usage: python scripts/live_shot.py <tag> <seq>
Saves live_<tag>_<seq>.png and appends every step to shots_<tag>.log.

The window is captured whole with PrintWindow, so the frame is the tester
window and nothing else: no taskbar, no desktop.

Shot 2 brings the window to the front and closes Market Watch, Data Window and
the toolbox with their own shortcuts. Shot 3 double-clicks the chart title to
maximise the chart pane. Later shots just capture.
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
logpath = 'shots_%s.log' % tag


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
    log('click %d,%d (window %dx%d at %d,%d)' % (x, y, w, h, l, t))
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
    log('window %dx%d -> %s' % (w, h, path))


hwnd = None
if os.environ.get('VISUAL') == '1':
    deadline = time.time() + 120
    while time.time() < deadline and not hwnd:
        hwnd = find_window()
        if not hwnd:
            time.sleep(2)
    log('visualisation window: %s' % hwnd)

if hwnd and os.environ.get('VISUAL') == '1':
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
        elif seq == '3':
            u.SetForegroundWindow(hwnd)
            time.sleep(0.5)
            click(hwnd, 0.30, 0.110, double=True)
            log('maximised the chart pane')
        elif seq == '4':
            l, t, w, h = rect(hwnd)
            log('layout check window %dx%d' % (w, h))
    except Exception as e:
        log('ui step failed: %r' % (e,))

if hwnd:
    capture(hwnd, 'live_%s_%s.png' % (tag, seq))
else:
    from PIL import ImageGrab
    ImageGrab.grab().save('live_%s_%s.png' % (tag, seq))
    log('fallback full-screen shot')
