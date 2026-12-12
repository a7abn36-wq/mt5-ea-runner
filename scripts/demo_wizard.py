"""Create a MetaQuotes-Demo account in the freshly installed MT5 terminal.

The MT5 setup wizard is the only way to get a free demo account without
credentials we would have to store, so this drives it with pyautogui and
saves a screenshot at every step for diagnosis.

Coordinates are for the windows-latest runner desktop (1024x768).
"""
import pyautogui, time, subprocess, sys

pyautogui.FAILSAFE = False
print('screen size:', pyautogui.size(), flush=True)


def shot(n):
    try:
        pyautogui.screenshot(n + '.png')
    except Exception as e:
        print('shot failed', n, e, flush=True)
    print('shot', n, flush=True)


subprocess.Popen([r"C:\Program Files\MetaTrader 5\terminal64.exe"])
time.sleep(80)
shot('demo_0_start')
pyautogui.click(567, 416); time.sleep(2)          # live update prompt: Later
shot('demo_1_liveupdate')
pyautogui.click(726, 609); time.sleep(4)          # Next
shot('demo_2_next')
pyautogui.click(726, 609); time.sleep(4)          # Next on the demo page
shot('demo_3_demopage')
pyautogui.click(362, 200); pyautogui.write("Test", interval=0.05)
pyautogui.click(362, 228); pyautogui.write("Tester", interval=0.05)
pyautogui.click(296, 257); pyautogui.write("1"); pyautogui.press("right")
pyautogui.write("1"); pyautogui.press("right"); pyautogui.write("1990", interval=0.1)
pyautogui.click(420, 299); pyautogui.write("ea.test.lab@example.com", interval=0.03)
for num in ["2025550143", "4155552671", "6502530000", "2125551234"]:
    pyautogui.click(497, 327); pyautogui.hotkey("ctrl", "a")
    pyautogui.write(num, interval=0.05)
    pyautogui.click(362, 200); time.sleep(1)
    px = pyautogui.pixel(470, 327)
    print(num, px, flush=True)
    if px[0] > 240 and px[1] > 240 and px[2] > 240:
        break
shot('demo_4_filled')
pyautogui.click(294, 516); time.sleep(1)          # agree checkbox
shot('demo_5_agree')
pyautogui.click(726, 609); time.sleep(30)         # Next
shot('demo_6_wait')
pyautogui.click(726, 609); time.sleep(40)         # Finish, terminal connects
shot('demo_7_done')
print('wizard finished', flush=True)
