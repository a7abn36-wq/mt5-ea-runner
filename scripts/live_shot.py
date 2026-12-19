"""Screenshot the screen while the Strategy Tester is still running.

Usage: python scripts/live_shot.py <tag> <seq>
Saves live_<tag>_<seq>.png in the working directory. Nothing is redrawn.

In visual mode the tester opens with its Journal pane expanded over the chart.
Shot 2 restores the pane split, shot 3 closes the Market Watch and Data Window
panes, and shot 4 maximises the chart pane so the dashboard strip fills the
frame.
"""
import os
import sys
import time

from PIL import ImageGrab

tag = sys.argv[1]
seq = sys.argv[2]


def click(x, y, double=False):
    import ctypes
    import pyautogui
    pyautogui.FAILSAFE = False
    ctypes.windll.user32.SetCursorPos(x, y)
    time.sleep(0.2)
    if double:
        pyautogui.doubleClick(x, y)
    else:
        pyautogui.click(x, y)
    time.sleep(0.9)


if os.environ.get('VISUAL') == '1':
    try:
        if seq == '2':
            click(240, 344, double=True)
            print('restored the pane split', flush=True)
        elif seq == '3':
            click(255, 84)
            click(1015, 84)
            print('closed the side panes', flush=True)
        elif seq == '4':
            click(310, 87, double=True)
            print('maximised the chart pane', flush=True)
    except Exception as e:
        print('ui step failed', e, flush=True)

img = ImageGrab.grab()
img.save('live_%s_%s.png' % (tag, seq))
print('live shot %s %s %sx%s' % (tag, seq, img.width, img.height), flush=True)
