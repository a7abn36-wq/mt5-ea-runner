"""Log in, install the product demo, then drive the Strategy Tester from the
terminal's own UI (the /config route is ignored while the terminal runs) and
capture the chart while the visual test draws.

Env: MQL5_USER, MQL5_PASS, SYMBOL, PERIOD, FROMDATE, TODATE, TAG
"""
import ctypes
import glob
import os
import subprocess
import sys
import time

import pyautogui

pyautogui.FAILSAFE = False
u = ctypes.windll.user32
URI = 'mql5buy://215569.Black+Wolf+Gold+EA/demo'
TAG = os.environ.get('TAG', 'mh')
STEP = 0


def shot(name):
    global STEP
    STEP += 1
    fn = 'mh_%02d_%s.png' % (STEP, name)
    pyautogui.screenshot(fn)
    print('shot', fn, pyautogui.size(), flush=True)


def ex5s():
    base = os.path.join(os.environ['APPDATA'], 'MetaQuotes')
    return [p for p in glob.glob(os.path.join(base, '**', '*.ex5'), recursive=True)
            if 'market' in p.lower() and 'wolf' in p.lower()]



def find_window(substr):
    found = []

    CB3 = ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)

    def cb3(h, _):
        n = u.GetWindowTextLengthW(h)
        if n:
            b = ctypes.create_unicode_buffer(n + 1)
            u.GetWindowTextW(h, b, n + 1)
            if u.IsWindowVisible(h) and substr in b.value:
                found.append(h)
        return True

    u.EnumWindows(CB3(cb3), 0)
    return found[0] if found else None


def focus_main():
    hwnd = None
    CB = ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)

    def cb(h, _):
        nonlocal hwnd
        n = u.GetWindowTextLengthW(h)
        if n:
            b = ctypes.create_unicode_buffer(n + 1)
            u.GetWindowTextW(h, b, n + 1)
            if u.IsWindowVisible(h) and 'MetaQuotes-Demo' in b.value and 'Visualization' not in b.value:
                hwnd = h
        return True

    u.EnumWindows(CB(cb), 0)
    if hwnd:
        u.ShowWindow(hwnd, 3)
        u.SetForegroundWindow(hwnd)
        time.sleep(1)
    return hwnd


subprocess.Popen([r'C:\Program Files\MetaTrader 5\terminal64.exe'])
time.sleep(70)
subprocess.run([sys.executable, 'scripts/dismiss_modal.py'], check=False)
time.sleep(3)
focus_main()
shot('started')

print('login', flush=True)
subprocess.Popen('start "" "%s"' % URI, shell=True)
time.sleep(18)
pyautogui.click(838, 228)
time.sleep(1)
pyautogui.hotkey('ctrl', 'a')
pyautogui.write(os.environ['MQL5_USER'], interval=0.04)
pyautogui.click(838, 289)
time.sleep(1)
pyautogui.hotkey('ctrl', 'a')
pyautogui.write(os.environ['MQL5_PASS'], interval=0.04)
time.sleep(1)
shot('login_filled')
pyautogui.click(838, 371)
time.sleep(25)
shot('logged_in')

print('install demo', flush=True)
subprocess.Popen('start "" "%s"' % URI, shell=True)
for i in range(1, 10):
    time.sleep(6)
    if ex5s():
        print('DEMO-EX5', ex5s()[0], flush=True)
        break
shot('after_install')
if not ex5s():
    print('NO-DEMO-EX5', flush=True)

print('opening the strategy tester', flush=True)
focus_main()
pyautogui.hotkey('ctrl', 'r')
time.sleep(5)
shot('tester_open')
pyautogui.click(81, 152)
time.sleep(3)
shot('single_selected')


def type_field(x, y, text, label):
    """Type straight into a tester field and confirm with Enter."""
    pyautogui.click(x, y)
    time.sleep(1.2)
    pyautogui.click(x, y)
    time.sleep(1.2)
    pyautogui.hotkey('ctrl', 'a')
    time.sleep(0.6)
    pyautogui.write(text, interval=0.09)
    time.sleep(1.2)
    shot('typed_' + label)
    pyautogui.press('enter')
    time.sleep(2)
    shot('field_' + label)


def pick_combo(arrow_x, arrow_y, text, label):
    """Open a tester combo's list, jump to the entry by typing, and take it."""
    pyautogui.click(arrow_x, arrow_y)
    time.sleep(1.5)
    shot('open_' + label)
    pyautogui.write(text, interval=0.08)
    time.sleep(1.5)
    shot('typed_' + label)
    pyautogui.press('enter')
    time.sleep(2)
    shot('picked_' + label)


type_field(330, 96, 'Market', 'expert')
type_field(300, 136, os.environ.get('SYMBOL', 'XAUUSD'), 'symbol')
type_field(525, 136, os.environ.get('PERIOD', 'M5'), 'period')
pick_combo(0, 0, '', 'skip_from')

pyautogui.click(523, 327)
time.sleep(1)
shot('visual_ticked')

print('start', flush=True)
pyautogui.click(975, 357)
time.sleep(10)
shot('started_test')

hwnd = None
for _ in range(20):
    hwnd = find_window('Visualization')
    if hwnd:
        u.ShowWindow(hwnd, 3)
        u.SetForegroundWindow(hwnd)
        print('visualisation window maximised', flush=True)
        break
    time.sleep(2)
time.sleep(3)
shot('visual_ready')
for i in range(1, 70):
    time.sleep(1.5)
    pyautogui.screenshot('hero_%s_%03d.png' % (TAG, i))
print('capture done', flush=True)
