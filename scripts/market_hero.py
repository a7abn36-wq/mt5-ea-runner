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
time.sleep(4)
shot('tester_open')

pyautogui.click(330, 103)
time.sleep(1)
pyautogui.hotkey('ctrl', 'a')
pyautogui.write('Market\\Black Wolf Gold EA', interval=0.03)
time.sleep(1)
pyautogui.press('enter')
time.sleep(2)
shot('expert_set')
pyautogui.click(300, 143)
time.sleep(1)
pyautogui.hotkey('ctrl', 'a')
pyautogui.write(os.environ.get('SYMBOL', 'XAUUSD'), interval=0.05)
time.sleep(1)
pyautogui.press('enter')
time.sleep(2)
pyautogui.click(525, 143)
time.sleep(1)
pyautogui.hotkey('ctrl', 'a')
pyautogui.write(os.environ.get('PERIOD', 'M5'), interval=0.05)
time.sleep(1)
pyautogui.press('enter')
time.sleep(1)
pyautogui.click(365, 171)
time.sleep(1)
pyautogui.hotkey('ctrl', 'a')
pyautogui.write(os.environ.get('FROMDATE', '2026.11.01'), interval=0.05)
pyautogui.click(500, 171)
time.sleep(1)
pyautogui.hotkey('ctrl', 'a')
pyautogui.write(os.environ.get('TODATE', '2026.12.01'), interval=0.05)
time.sleep(1)
pyautogui.click(523, 326)
time.sleep(1)
shot('settings_set')

print('start', flush=True)
pyautogui.click(975, 357)
time.sleep(8)
shot('started_test')
for i in range(1, 70):
    time.sleep(1.5)
    pyautogui.screenshot('hero_%s_%03d.png' % (TAG, i))
print('capture done', flush=True)
