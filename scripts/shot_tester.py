"""Screenshot the Strategy Tester window MT5 itself draws.

Clicks the Graph tab (the tester's own balance/equity graph of the finished
run), then the Backtest tab (its results table), then back to Settings, and
saves one screenshot for each. Nothing here redraws the result.

Usage: python scripts/shot_tester.py <tag>
"""
import ctypes, sys, time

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


def pick():
    ws = windows()
    print('windows:', [t for _, t in ws][:20], flush=True)
    for want in ('Strategy Tester', 'MetaTrader 5'):
        for hwnd, title in ws:
            if want.lower() in title.lower():
                return hwnd, title
    return None, None


hwnd, title = pick()
if hwnd:
    print('focus:', title, flush=True)
    u.ShowWindow(hwnd, SW_MAXIMIZE)
    u.SetForegroundWindow(hwnd)
    time.sleep(3)
else:
    print('no terminal window found', flush=True)

import pyautogui  # noqa: E402

pyautogui.FAILSAFE = False
tag = sys.argv[1] if len(sys.argv) > 1 else 'run1'

# Strategy Tester tabs: Overview | Settings | Inputs | Backtest | Graph | Agents | Journal
from PIL import ImageStat


def grab(name, x, tag, tries=3, wait=4):
    """Click a tester tab, wait for it to render, and only keep a capture that
    actually has content. A blank or half-rendered image is worse than none."""
    img = None
    for attempt in range(1, tries + 1):
        pyautogui.click(x, 354)
        time.sleep(wait)
        img = pyautogui.screenshot()
        sd = ImageStat.Stat(img.convert('L')).stddev[0]
        print('capture %s attempt %d stddev %.1f' % (name, attempt, sd), flush=True)
        if sd > 12:
            img.save('tester_%s_%s.png' % (name, tag))
            print('saved tester_%s_%s.png' % (name, tag), flush=True)
            return True
        time.sleep(wait)
    if img is not None:
        img.save('tester_%s_%s.png' % (name, tag))
    print('CAPTURE-BLANK %s' % name, flush=True)
    return False


for name, x in (('graph', 292), ('backtest', 241), ('window', 147)):
    try:
        grab(name, x, tag)
    except Exception as e:
        print('screenshot failed for', name, e, flush=True)
