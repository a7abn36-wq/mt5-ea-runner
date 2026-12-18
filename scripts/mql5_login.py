"""Log the terminal into MQL5.community (needed for the Market demo to run)."""
import ctypes
import subprocess
import sys
import time

import pyautogui

pyautogui.FAILSAFE = False
u = ctypes.windll.user32
import os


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


subprocess.Popen([r'C:\Program Files\MetaTrader 5\terminal64.exe'])
time.sleep(70)
subprocess.run([sys.executable, 'scripts/dismiss_modal.py'], check=False)
time.sleep(3)
subprocess.Popen('start "" "mql5buy://215569.Black+Wolf+Gold+EA/demo"', shell=True)
time.sleep(20)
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
pyautogui.click(838, 371)
time.sleep(25)
print('LOGIN-WINDOWS', titles()[:6], flush=True)
GetProc = subprocess.run(['tasklist', '/FI', 'IMAGENAME eq terminal64.exe'], capture_output=True, text=True)
print('terminal running:', 'terminal64' in GetProc.stdout, flush=True)
