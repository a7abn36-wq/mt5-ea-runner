"""Probe: can this runner obtain the Market demo of product 215569?

Opens the product's mql5buy:// demo link, screenshots every stage, and lists
every .ex5 the terminal has on disk afterwards. Nothing is installed by hand.
"""
import ctypes, glob, os, subprocess, sys, time

import pyautogui

pyautogui.FAILSAFE = False
u = ctypes.windll.user32
STEP = 0


def shot(name):
    global STEP
    STEP += 1
    fn = 'probe_%02d_%s.png' % (STEP, name)
    try:
        pyautogui.screenshot(fn)
        print('shot', fn, pyautogui.size(), flush=True)
    except Exception as e:
        print('shot failed', name, e, flush=True)


def windows():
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


def dump(tag):
    ws = windows()
    print('--- windows (%s): %s' % (tag, ws[:15]), flush=True)
    return ws


subprocess.Popen([r'C:\Program Files\MetaTrader 5\terminal64.exe'])
time.sleep(75)
dump('start')
shot('started')
subprocess.run([sys.executable, 'scripts/dismiss_modal.py'], check=False)
time.sleep(5)
shot('after_modal')

print('opening mql5buy demo link', flush=True)
subprocess.Popen('start "" "mql5buy://215569.Black+Wolf+Gold+EA/demo"', shell=True)
time.sleep(30)
dump('after_uri')
shot('after_uri')
subprocess.run([sys.executable, 'scripts/dismiss_modal.py'], check=False)
time.sleep(5)
shot('after_uri_modal')

time.sleep(45)
dump('wait')
shot('after_wait')
subprocess.run([sys.executable, 'scripts/dismiss_modal.py'], check=False)
time.sleep(5)
shot('after_wait_modal')

base = os.path.join(os.environ['APPDATA'], 'MetaQuotes')
lines = []
for pat in ('**/MQL5/Experts/**/*.ex5', '**/MQL5/Market/**/*', '**/*.ex5'):
    for p in glob.glob(os.path.join(base, pat), recursive=True):
        try:
            lines.append('%s %d' % (p, os.path.getsize(p)))
        except OSError:
            pass
lines = sorted(set(lines))
with open('probe_files.txt', 'w', encoding='utf-8') as f:
    f.write('\n'.join(lines) + '\n')
print('files found: %d' % len(lines), flush=True)
for l in lines[:40]:
    print('F', l, flush=True)
