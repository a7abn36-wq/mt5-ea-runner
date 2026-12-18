"""Screenshot the Strategy Tester's own tabs at a configurable layout.

Usage: python scripts/shot_tester2.py <tag> <tab_y> <x_graph> <x_backtest>
Captures the Graph tab (the tester's balance/equity drawing) and the Backtest
tab (its results table) after maximising the tester window.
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


tag = sys.argv[1] if len(sys.argv) > 1 else 'run'
tab_y = int(sys.argv[2]) if len(sys.argv) > 2 else 354
x_graph = int(sys.argv[3]) if len(sys.argv) > 3 else 292
x_back = int(sys.argv[4]) if len(sys.argv) > 4 else 241

hwnd = None
for want in ('Strategy Tester', 'MetaTrader 5'):
    for h, t in windows():
        if want.lower() in t.lower():
            hwnd = h
            break
    if hwnd:
        break
if hwnd:
    u.ShowWindow(hwnd, SW_MAXIMIZE)
    u.SetForegroundWindow(hwnd)
    time.sleep(2)

import pyautogui  # noqa: E402
from PIL import ImageStat  # noqa: E402

pyautogui.FAILSAFE = False
print('screen', pyautogui.size(), flush=True)
for name, x in (('graph', x_graph), ('backtest', x_back)):
    pyautogui.click(x, tab_y)
    time.sleep(5)
    img = pyautogui.screenshot()
    sd = ImageStat.Stat(img.convert('L')).stddev[0]
    fn = 'tester_%s_%s.png' % (name, tag)
    img.save(fn)
    print('saved', fn, 'stddev %.1f' % sd, flush=True)
