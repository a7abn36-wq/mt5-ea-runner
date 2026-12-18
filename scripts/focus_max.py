"""Maximise the MT5 window that is drawing the test and report its size."""
import ctypes, sys, time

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


ws = windows()
print('windows:', [t for _, t in ws][:15], flush=True)
picked = None
for want in ('Strategy Tester', 'MetaTrader 5', 'XAUUSD'):
    for h, t in ws:
        if want.lower() in t.lower():
            picked = (h, t)
            break
    if picked:
        break
if picked:
    h, t = picked
    u.ShowWindow(h, SW_MAXIMIZE)
    u.SetForegroundWindow(h)
    print('maximised:', t, flush=True)
    time.sleep(2)
    import pyautogui
    pyautogui.hotkey('win', 'up')
    time.sleep(1)
    print('screen', pyautogui.size(), flush=True)
else:
    print('no window found', flush=True)
