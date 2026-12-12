"""Screenshot the screen while the Strategy Tester is still running.

Usage: python scripts/live_shot.py <tag> <seq>
Saves live_<tag>_<seq>.png in the working directory. Nothing is redrawn.
"""
import sys
from PIL import ImageGrab

tag = sys.argv[1]
seq = sys.argv[2]
img = ImageGrab.grab()
img.save('live_%s_%s.png' % (tag, seq))
print('live shot %s %s %sx%s' % (tag, seq, img.width, img.height), flush=True)
