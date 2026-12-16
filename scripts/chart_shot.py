"""Focus the MetaTrader window, clear the docked panels, go full screen and
screenshot the chart.

Usage: python scripts/chart_shot.py <tag> <seq> [panels]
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
panels = len(sys.argv) > 3 and sys.argv[3] == 'panels'

ws = windows()
print('windows:', [t for _, t in ws][:20], flush=True)
hwnd = None
for want in ('MetaQuotes', 'MetaTrader'):
    for h, title in ws:
        if want.lower() in title.lower() and 'GitHub' not in title:
            hwnd = h
            break
    if hwnd:
        break
if hwnd:
    u.ShowWindow(hwnd, SW_MAXIMIZE)
    u.SetForegroundWindow(hwnd)
    print('focused terminal', flush=True)
    time.sleep(3)
else:
    print('no terminal window found', flush=True)

if panels:
    import pyautogui
    pyautogui.FAILSAFE = False
    # click inside the terminal first: SetForegroundWindow alone can be refused
    pyautogui.click(500, 180)
    time.sleep(2)
    for keys, label in ((('ctrl', 'm'), 'market watch'), (('ctrl', 'n'), 'navigator'),
                        (('ctrl', 't'), 'toolbox')):
        try:
            pyautogui.hotkey(*keys)
            print('toggled', label, flush=True)
        except Exception as e:
            print('toggle failed', label, e, flush=True)
        time.sleep(2)
    try:
        pyautogui.moveTo(1010, 745)
        pyautogui.press('f11')
        print('full screen', flush=True)
    except Exception as e:
        print('f11 failed', e, flush=True)
    time.sleep(4)

img = ImageGrab.grab()
sd = ImageStat.Stat(img.convert('L')).stddev[0]
print('stddev %.1f size %sx%s' % (sd, img.width, img.height), flush=True)
img.save('chart_%s_%s.png' % (tag, seq))
print('saved chart_%s_%s.png' % (tag, seq), flush=True)
