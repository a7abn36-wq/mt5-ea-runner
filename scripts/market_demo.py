"""Log the terminal into MQL5.community and install product 215569's demo.

Credentials come from MQL5_USER / MQL5_PASS in the environment (repository
secrets). The terminal is left running; the demo .ex5 is copied to
gold_demo.ex5 in the working directory.
"""
import ctypes
import glob
import os
import shutil
import subprocess
import sys
import time

import pyautogui

pyautogui.FAILSAFE = False
u = ctypes.windll.user32
STEP = 0
URI = 'mql5buy://215569.Black+Wolf+Gold+EA/demo'


def shot(name):
    global STEP
    STEP += 1
    fn = 'mkt_%02d_%s.png' % (STEP, name)
    pyautogui.screenshot(fn)
    print('shot', fn, pyautogui.size(), flush=True)


def titles():
    out = []
    CB = ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)

    def cb(h, _):
        n = u.GetWindowTextLengthW(h)
        if n:
            b = ctypes.create_unicode_buffer(n + 1)
            u.GetWindowTextW(h, b, n + 1)
            if u.IsWindowVisible(h):
                out.append(b.value)
        return True

    u.EnumWindows(CB(cb), 0)
    return out


def ex5s():
    base = os.path.join(os.environ['APPDATA'], 'MetaQuotes')
    hits = []
    for p in glob.glob(os.path.join(base, '**', '*.ex5'), recursive=True):
        low = p.lower()
        if 'market' in low or 'wolf' in low:
            try:
                hits.append((p, os.path.getsize(p)))
            except OSError:
                pass
    return hits


def report(tag):
    print('--- %s windows: %s' % (tag, titles()[:12]), flush=True)
    for p, s in ex5s():
        print('EX5 %s %d' % (p, s), flush=True)


subprocess.Popen([r'C:\Program Files\MetaTrader 5\terminal64.exe'])
time.sleep(70)
subprocess.run([sys.executable, 'scripts/dismiss_modal.py'], check=False)
time.sleep(4)
shot('started')

print('opening demo link to raise the login panel', flush=True)
subprocess.Popen('start "" "%s"' % URI, shell=True)
time.sleep(20)
shot('login_panel')
report('login_panel')

# the community login panel sits on the right of the terminal window
pyautogui.click(838, 228)
time.sleep(1)
pyautogui.hotkey('ctrl', 'a')
pyautogui.write(os.environ['MQL5_USER'], interval=0.04)
time.sleep(1)
pyautogui.click(838, 289)
time.sleep(1)
pyautogui.hotkey('ctrl', 'a')
pyautogui.write(os.environ['MQL5_PASS'], interval=0.04)
time.sleep(1)
shot('filled')
pyautogui.click(838, 371)
time.sleep(25)
shot('after_login')
report('after_login')

print('re-opening the demo link now that we are logged in', flush=True)
subprocess.Popen('start "" "%s"' % URI, shell=True)
for i in range(1, 13):
    time.sleep(5)
    shot('uri_wait_%02d' % i)
    if i in (2, 6, 12):
        report('uri_wait_%02d' % i)

hits = ex5s()
if hits:
    src = max(hits, key=lambda t: t[1])[0]
    shutil.copy2(src, 'gold_demo.ex5')
    print('COPIED %s -> gold_demo.ex5 %d bytes' % (src, os.path.getsize('gold_demo.ex5')), flush=True)
else:
    print('NO-DEMO-EX5', flush=True)
