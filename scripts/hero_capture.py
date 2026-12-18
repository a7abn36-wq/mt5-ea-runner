"""Capture the visual tester's chart while it draws.

Usage: python scripts/hero_capture.py <tag> <count> <interval>
"""
import ctypes
import sys
import time

u = ctypes.windll.user32
SW_MAXIMIZE = 3


def windows():
    out = []
    CB = ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)

    def cb(h, _):
        n = u.GetWindowTextLengthW(h)
        if n:
            b = ctypes.create_unicode_buffer(n + 1)
            u.GetWindowTextW(h, b, n + 1)
            if u.IsWindowVisible(h):
                out.append((h, b.value))
        return True

    u.EnumWindows(CB(cb), 0)
    return out


tag = sys.argv[1] if len(sys.argv) > 1 else 'hero'
count = int(sys.argv[2]) if len(sys.argv) > 2 else 60
interval = float(sys.argv[3]) if len(sys.argv) > 3 else 1.5

deadline = time.time() + 120
hwnd = None
while time.time() < deadline and not hwnd:
    for h, t in windows():
        if 'strategy tester visualization' in t.lower():
            hwnd = h
            print('visual window:', t, flush=True)
            break
    if not hwnd:
        time.sleep(2)

if hwnd:
    u.ShowWindow(hwnd, SW_MAXIMIZE)
    u.SetForegroundWindow(hwnd)
    time.sleep(1)
else:
    print('no visualization window', flush=True)

import pyautogui  # noqa: E402

pyautogui.FAILSAFE = False
print('screen', pyautogui.size(), flush=True)
for i in range(1, count + 1):
    fn = 'hero_%s_%03d.png' % (tag, i)
    try:
        pyautogui.screenshot(fn)
        print('shot', fn, flush=True)
    except Exception as e:
        print('shot failed', fn, e, flush=True)
    time.sleep(interval)
