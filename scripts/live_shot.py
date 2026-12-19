"""Screenshot the screen while the Strategy Tester is still running.

Usage: python scripts/live_shot.py <tag> <seq>
Saves live_<tag>_<seq>.png in the working directory. Nothing is redrawn.

In visual mode the tester window opens on its Journal tab, which covers the
chart, so the Trade tab is selected first.
"""
import os
import sys
import time

from PIL import ImageGrab

tag = sys.argv[1]
seq = sys.argv[2]

if os.environ.get('VISUAL') == '1':
    try:
        import ctypes
        import pyautogui
        pyautogui.FAILSAFE = False
        ctypes.windll.user32.SetCursorPos(46, 344)
        time.sleep(0.2)
        pyautogui.click(46, 344)
        time.sleep(0.8)
        print('selected Trade tab', flush=True)
    except Exception as e:
        print('tab click failed', e, flush=True)

img = ImageGrab.grab()
img.save('live_%s_%s.png' % (tag, seq))
print('live shot %s %s %sx%s' % (tag, seq, img.width, img.height), flush=True)
