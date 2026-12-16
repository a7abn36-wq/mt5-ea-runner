"""Dismiss the One Click Trading / Algo Trading disclaimer dialogs that block
the terminal on first start. Clicks the accept button if such a dialog exists.
Usage: python scripts/dismiss_modal.py
"""
import ctypes, sys, time

u = ctypes.windll.user32
WM_CLICK = 0x00F5

def text_of(h):
    n = u.GetWindowTextLengthW(h)
    b = ctypes.create_unicode_buffer(n + 1)
    u.GetWindowTextW(h, b, n + 1)
    return b.value

def class_of(h):
    b = ctypes.create_unicode_buffer(256)
    u.GetClassNameW(h, b, 256)
    return b.value

found = []

CB = ctypes.WINFUNCTYPE(ctypes.c_bool, ctypes.c_void_p, ctypes.c_void_p)

def walk(hwnd, _):
    if not u.IsWindowVisible(hwnd):
        return True
    t = text_of(hwnd)
    if "One Click Trading" in t or "Disclaimer" in t or "Algo Trading" in t:
        found.append(hwnd)
        # look for the accept button among children
        kids = []
        def kid(h, _):
            kids.append(h)
            return True
        u.EnumChildWindows(hwnd, CB(kid), 0)
        for k in kids:
            kt = text_of(k)
            if kt.lower().startswith("i accept") or kt.lower() == "ok":
                u.SendMessageW(k, WM_CLICK, 0, 0)
                print("clicked:", kt)
        # if nothing matched, close with escape
        u.PostMessageW(hwnd, 0x0100, 0x1B, 0)
    return True

u.EnumWindows(CB(walk), 0)
print("dialogs seen:", len(found))
