"""Screenshot the screen repeatedly while a visual tester run is drawing.

Usage: python scripts/vis_capture.py <tag> <count> <interval>
"""
import sys
import time

import pyautogui

tag = sys.argv[1] if len(sys.argv) > 1 else 'vis'
count = int(sys.argv[2]) if len(sys.argv) > 2 else 40
interval = float(sys.argv[3]) if len(sys.argv) > 3 else 4.0
pyautogui.FAILSAFE = False
for i in range(1, count + 1):
    fn = 'vis_%s_%03d.png' % (tag, i)
    try:
        pyautogui.screenshot(fn)
        print('shot', fn, pyautogui.size(), flush=True)
    except Exception as e:
        print('shot failed', fn, e, flush=True)
    time.sleep(interval)
