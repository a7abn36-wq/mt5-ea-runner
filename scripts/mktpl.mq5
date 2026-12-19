//+------------------------------------------------------------------+
//| mktpl.mq5 - saves the chart template the visual tester uses.      |
//| Trade history (the tester's arrows) off, trade levels (the open   |
//| position's stop and target lines) on, no indicators attached.     |
//+------------------------------------------------------------------+
void OnStart()
{
   ChartSetInteger(0, CHART_SHOW_TRADE_HISTORY, false);
   ChartSetInteger(0, CHART_SHOW_TRADE_LEVELS, true);
   ChartSetInteger(0, CHART_SHOW_GRID, true);
   bool ok = ChartSaveTemplate(0, "BWGoldDemo");
   int h = FileOpen("mktpl.txt", FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(h != INVALID_HANDLE)
   {
      FileWrite(h, "saved=" + (ok ? "yes" : "no"));
      FileWrite(h, "trades=" + IntegerToString((int)ChartGetInteger(0, CHART_SHOW_TRADE_HISTORY)));
      FileWrite(h, "levels=" + IntegerToString((int)ChartGetInteger(0, CHART_SHOW_TRADE_LEVELS)));
      FileClose(h);
   }
   Print("mktpl: saved=", ok);
}
