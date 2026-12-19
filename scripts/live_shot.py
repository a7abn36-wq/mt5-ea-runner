"""Screenshot the screen while the Strategy Tester is still running.

Usage: python scripts/live_shot.py <tag> <seq>
Saves live_<tag>_<seq>.png in the working directory. Nothing is redrawn.

In visual mode the tester opens with its Journal pane expanded over the chart,
so the second shot restores the pane split before grabbing.
"""
import os
import sys
import time

from PIL import ImageGrab

tag = sys.argv[1]
seq = sys.argv[2]

if os.environ.get('VISUAL') == '1' and seq == '2':
    try:
        import ctypes
        import pyautogui
        pyautogui.FAILSAFE = False
        ctypes.windll.user32.SetCursorPos(240, 344)
        time.sleep(0.2)
        pyautogui.doubleClick(240, 344)
        time.sleep(1.2)
        print('toggled the journal pane', flush=True)
    except Exception as e:
        print('pane toggle failed', e, flush=True)

img = ImageGrab.grab()
img.save('live_%s_%s.png' % (tag, seq))
print('live shot %s %s %sx%s' % (tag, seq, img.width, img.height), flush=True)
