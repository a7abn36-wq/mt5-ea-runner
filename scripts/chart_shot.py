"""Maximise the MT5 window and screenshot the chart.

Usage: python scripts/chart_shot.py <tag> <seq>
Saves chart_<tag>_<seq>.png in the working directory.
"""
import ctypes, sys, time
from PIL import ImageGrab, ImageStat

u = ctypes.windll.user32
SW_MAXIMIZE = 3


def windows():
    out = []
    CB = ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)

    def cb(hwnd, _):
        n = u.GetWindowTextLengthW(hwnd)
        if n:
            b = ctypes.create_unicode_buffer(n + 1)
            u.GetWindowTextW(hwnd, b, n + 1)
            if u.IsWindowVisible(hwnd):
                out.append((hwnd, b.value))
        return True

    u.EnumWindows(CB(cb), 0)
    return out


tag = sys.argv[1] if len(sys.argv) > 1 else 'chart'
seq = sys.argv[2] if len(sys.argv) > 2 else '1'

ws = windows()
print('windows:', [t for _, t in ws][:20], flush=True)
hwnd = None
for want in ('MetaTrader 5', 'MetaTrader'):
    for h, title in ws:
        if want.lower() in title.lower():
            hwnd = h
            break
    if hwnd:
        break
if hwnd:
    u.ShowWindow(hwnd, SW_MAXIMIZE)
    u.SetForegroundWindow(hwnd)
    print('focused MetaTrader', flush=True)
    time.sleep(3)
else:
    print('no terminal window found', flush=True)

img = ImageGrab.grab()
sd = ImageStat.Stat(img.convert('L')).stddev[0]
print('stddev %.1f size %sx%s' % (sd, img.width, img.height), flush=True)
img.save('chart_%s_%s.png' % (tag, seq))
print('saved chart_%s_%s.png' % (tag, seq), flush=True)
